using System.Text.Json;
using Encore.Client;
using Encore.Shared;
using Godot;

namespace Encore.GodotHost;

// Exercise the shipping socket, wire format, seat store and server together, without animation delays.
public partial class LinkProbe : RefCounted
{
    readonly Gateway[] _links = new Gateway[3];
    readonly StageMessage[] _views = new StageMessage[2];
    int _checks;

    void Check(bool ok, string description)
    {
        _checks++;
        if (!ok) throw new InvalidOperationException(description);
    }

    void Update(int seat, StageMessage packet)
    {
        var view = packet.State;
        Check(view.Deck.Length == view.Board.Remaining[0], "own deck size");
        Check(view.Deck.SequenceEqual(view.Deck.Order(StringComparer.Ordinal)), "hidden draw order");
        Check(view.Board.Side == 0 || view.Offers.Length + view.Hints.Length == 0, "private offer and hints");
        Check(packet.Cause == "score" || packet.Bands == null, "private list");
        foreach (var frame in packet.Frames.Where(f => f.Side == 1))
        {
            if (frame.Kind == "draw") Check(frame.Card == null, "opponent draw");
            if (frame.Kind == "boost") Check(frame.Targets is [], "opponent buff");
        }
        _views[seat] = packet;
    }

    public async void Run(SceneTree tree, string file, string cache)
    {
        try
        {
            var settings = JsonSerializer.Deserialize<OnlineSettings>(File.ReadAllBytes(file), Data.Json)!;
            var catalog = Catalog.Load(Concert.ContentPath());
            var deadline = Time.GetTicksMsec() + 90000;
            string? refusal = null;

            Gateway Connect(int seat)
            {
                var store = new SeatCache(cache + seat, settings);
                var client = new Gateway(settings, () => new WebSocketTransport(Path.GetDirectoryName(file)!),
                    store, seat == 2 ? "wrong" : catalog.Signature, "base", store.Read()?.Key);
                client.Stage += message => Update(seat, message);
                client.Problem += reason => {
                    if (seat == 0 && reason == "deck") refusal = reason;
                    else Check(seat == 2 && reason == "version", "unexpected " + reason);
                };
                return _links[seat] = client;
            }

            async Task Until(Func<bool> condition, [System.Runtime.CompilerServices.CallerArgumentExpression("condition")] string wait = "")
            {
                while (!condition())
                {
                    await ToSignal(tree, SceneTree.SignalName.ProcessFrame);
                    var now = Time.GetTicksMsec();
                    if (now > deadline) throw new TimeoutException($"{wait} " + string.Join(", ", _links.Select(c => $"{c.State}@{c.Revision}")));
                    foreach (var c in _links) c.Pump((long)now);
                }
            }

            var a = Connect(0);
            var b = Connect(1);
            var wrong = Connect(2);
            await Until(() => wrong.State == LinkState.Version && a.State == LinkState.Ready && b.State == LinkState.Ready);
            var sets = catalog.Presets;
            a.Queue(sets["late"] with { Lead = "summer" });
            await Until(() => refusal == "deck");
            a.Queue(sets["session"]);
            await Until(() => a.State == LinkState.Waiting);
            a.Cancel();
            await Until(() => a.State == LinkState.Ready);
            a.Queue(sets["session"]);
            await Until(() => a.State == LinkState.Waiting);
            b.Queue(sets["late"]);
            await Until(() => a.Room != null && b.Room != null);
            var room = a.Room!;
            Check(room == b.Room && _views[0].Key != _views[1].Key, "two distinct seats");
            Check(a.Act(new Redraw(room, a.Revision, [0, 2])), "mulligan");
            await Until(() => _views[0].Held);
            Check(b.Act(new Redraw(room, b.Revision, [1])), "second mulligan");
            await Until(() => a.Revision == 1 && b.Revision == 1);
            var mover = _links[_views[0].State.Board.Side];
            Check(mover.Act(new Play(room, 1, 100001, 0)), "send invalid action");
            await Until(() => !mover.Pending);
            Check(mover.Revision == 1, "resync in place");
            bool resumed = false;
            while (a.State != LinkState.Finished)
            {
                var x = _views[0].State.Board;
                var y = _views[1].State.Board;
                Check(x.Side == 1 - y.Side && x.Skills[0] == y.Skills[1], "seat order");
                // Discounts are personal. Identity, order and points are public.
                static (int, string, int) Public(Face card) => (card.Uid, card.Id, card.Value);
                Check(x.Stage.Select(Public).SequenceEqual(y.Stage.Select(Public)), "same performers");
                Check(x.Hearts.SequenceEqual(y.Hearts.Reverse()), "same score");
                Check(x.Hand.Length == y.OtherCount && y.Hand.Length == x.OtherCount, "hand sizes");
                int rev = a.Revision;
                if (!resumed && rev >= 6)
                {
                    var before = Data.Encode(_views[0].State);
                    a.Dispose();
                    a = Connect(0);
                    await Until(() => a.State == LinkState.Playing);
                    Check(a.Revision == rev && a.Room == room && before.SequenceEqual(Data.Encode(_views[0].State)),
                        "rejoin from disk");
                    resumed = true;
                }
                var actor = _links[x.Side];
                var command = Choose(_views[x.Side]);
                Check(actor.Act(command) && !actor.Act(command), "one action in flight");
                await Until(() => a.Revision > rev && b.Revision > rev);
            }

            var left = _views[0];
            var right = _views[1];
            Check(resumed && left.Cause == "score" && right.Cause == "score", "full game");
            Check(left.State.Winner == 1 - right.State.Winner, "winning seat");
            Check(left.Bands![0].Preset == "session" && right.Bands![0].Preset == "late", "result order");
            Check(Data.Encode(left.Bands).SequenceEqual(Data.Encode(right.Bands!.Reverse().ToArray())), "same lists");
            a.Leave();
            b.Leave();
            await Until(() => a.State == LinkState.Ready && b.State == LinkState.Ready);
            Check(!File.Exists(cache + "0") && !File.Exists(cache + "1"), "seat cleanup");
            GD.Print($"PASS network {_checks} checks {left.Rev} revisions, resume, version, deck, cancel, sync");
            tree.Quit();
        }
        catch (Exception e)
        {
            GD.PrintErr(e);
            tree.Quit(1);
        }
        finally
        {
            foreach (var link in _links) link?.Dispose();
        }
    }

    static ActionRequest Choose(StageMessage packet)
    {
        var s = packet.State;
        string id = packet.Room;
        int rev = packet.Rev;
        if (s.Offers.Length > 0) return new Pick(id, rev, s.Offers[0].Ids[0]);
        foreach (var hint in s.Hints)
            if (hint.Targets.Length > 0) return new Play(id, rev, hint.Uid, hint.Targets[0]);
        return new Pass(id, rev);
    }
}
