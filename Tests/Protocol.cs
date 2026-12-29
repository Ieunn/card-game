using System.Diagnostics.Metrics;
using System.Text;
using System.Text.Json;
using Encore.Rules;
using Encore.Shared;
using Encore.Matches;
using Encore.Server;

internal sealed class Protocol(MatchSettings settings, Catalog content, Meter meter)
{
    sealed class Account : IIdentityVerifier
    {
        public ValueTask<string?> VerifyAsync(string provider, string proof, CancellationToken cancel) =>
            ValueTask.FromResult(provider == "account" ? proof : null);
    }

    sealed class Client : IOutbound
    {
        public Peer Peer { get; }
        public bool Closed { get; private set; }
        public bool Saturated { get; set; }
        public int Count { get; private set; }
        public Response Last { get; private set; } = null!;
        public StageMessage Stage { get; private set; } = null!;
        public Snapshot State => Stage.State;
        public string Token => Stage.Key;
        public string Room => Stage.Room;
        public int Revision => Stage.Rev;
        public bool Active => State.Board.Side == 0;
        public string Cause => Stage.Cause;

        public Client() => Peer = new Peer(this);
        public void Abort() => Closed = true;
        public bool TryWrite(Response message)
        {
            if (Closed || Saturated) return false;
            Count++;
            Last = Wire.ReadResponse(Wire.Encode(message));
            if (Last is StageMessage stage) Stage = stage;
            return true;
        }
    }

    const long Start = 401;
    long _now = Start;
    int _checks;
    Lobby _lobby = new(settings, content, new GuestIdentity(), meter);

    public static async Task Check(string path)
    {
        var settings = Data.Load<ServerSettings>(AppContext.BaseDirectory, "server");
        settings.Validate();
        using var meter = new Meter("Encore.Test");
        var tests = new Protocol(settings.Matches, Catalog.Load(path), meter);
        await tests.Queue();
        await tests.Seats();
        await tests.Clocks();
        await tests.Away();
        await tests.Identity();
        await tests.Editions();
        await tests.ConcurrentPlay();
        await tests.Upgrade();
        await tests.SlowConsumer();
        Console.WriteLine($"PASS server {tests._checks} protocol checks");
    }

    void Assert(bool ok, string name)
    {
        if (!ok) throw new Exception("Server: " + name);
        _checks++;
    }

    ValueTask Send(Client client, Request packet) =>
        _lobby.Accept(client.Peer, Wire.ReadRequest(Wire.Encode(packet))!, _now);

    async Task<Client> Join(string token = "", string? account = null, string? build = null)
    {
        var c = new Client();
        await Send(c, new Hello(build ?? content.Signature, account == null ? "guest" : "account", account ?? "", token));
        return c;
    }

    ValueTask Enter(Client client, string set) => Send(client, new Enqueue(content.Presets[set], []));
    ValueTask Keep(Client c, int[] indices, int? at = null) =>
        Send(c, new Redraw(c.Room, at ?? c.Revision, indices));
    ValueTask Skip(Client c, int? at = null) => Send(c, new Pass(c.Room, at ?? c.Revision));

    async Task<Client[]> Pair(MatchSettings? limits = null)
    {
        _lobby = new Lobby(limits ?? settings, content, new GuestIdentity(), meter);
        _now = Start;
        var a = await Join();
        var b = await Join();
        await Enter(a, "rush");
        await Enter(b, "late");
        Assert(a.Room == b.Room && a.Token != b.Token && a.Revision == 0, "two seats");
        return [a, b];
    }

    void Advance(int seconds)
    {
        _now += seconds * 1000L;
        _lobby.Tick(_now);
    }

    async Task Queue()
    {
        foreach (var text in new[] { "null", "[]", "{}", "{", "{\"kind\":null}",
                     "{\"kind\":\"a\",\"kind\":\"b\"}", "{\"kind\":\"act\",\"rev\":1.5}" })
        {
            Request? parsed = null;
            try { parsed = Wire.ReadRequest(Encoding.UTF8.GetBytes(text)); }
            catch (Exception ex) when (ex is JsonException or NotSupportedException) { }
            Assert(parsed == null, "invalid packet " + text);
        }
        var a = await Join();
        Assert(a.Last is Ready, "ready");
        await Enter(a, "session");
        await Enter(a, "rush");
        Assert(a.Last is Waiting && a.Count == 2, "duplicate queue");
        Advance(settings.QueueSeconds);
        Assert(a.Last is Ready { Reason: "nobody" }, "queue timeout");
        await Enter(a, "rush");
        await Send(a, new Cancel());
        Assert(a.Last is Ready, "cancel");
        var band = content.Presets["rush"];
        string[] illegal = [.. band.Cards];
        illegal[3] = illegal[0];
        foreach (var item in new[] { band with { Cards = illegal }, band with { Cards = [] },
                     band with { Cards = new string[band.Cards.Length] }, band with { Lead = "absent" } })
        {
            await Send(a, new Enqueue(item, []));
            Assert(a.Last is Refusal { Code: "deck" }, "illegal deck");
        }
        var safe = _lobby.PublicBand(new Enqueue(band with { Name = "ignored", Preset = "late" },
            new() { ["outfit"] = "night", ["sleeve"] = "night", ["extra"] = "unknown" }));
        Assert(safe.Style!.Count == 1 && safe.Style["outfit"] == "night" && safe.Name == null
            && safe.Preset == "rush", "untrusted metadata stripped");
        await Enter(a, "rush");
        _lobby.Disconnect(a.Peer, _now);
        var b = await Join();
        await Enter(b, "rush");
        Assert(b.Last is Waiting, "disconnect removed ticket");
        await Pair(settings with { MaxRooms = 1 });
        var full = await Join();
        await Enter(full, "rush");
        Assert(full.Last is Refusal { Code: "busy" }, "room limit");
    }

    async Task Seats()
    {
        var clients = await Pair();
        var old = clients[0];
        var b = clients[1];
        var hand = old.State.Board.Hand;
        await Keep(old, [1, 1]);
        Assert(!old.Stage.Held, "duplicate redraw");
        await Keep(old, [0]);
        await Keep(old, [2]);
        Assert(old.Revision == 0 && old.Stage.Held, "only one redraw");
        _lobby.Disconnect(old.Peer, _now);
        Assert(b.Last is Presence { AwayMs: > 0 }, "absence");
        var a = clients[0] = await Join(old.Token);
        Assert(a.Stage.Held && a.State.Board.Hand.SequenceEqual(hand),
            "restore redraw");
        Assert(a.Stage.Bands == null && a.State.Board.OtherCount == hand.Length && a.State.Deck.SequenceEqual(a.State.Deck.Order(StringComparer.Ordinal)), "hidden deck lists");
        Assert(b.Last is Presence { AwayMs: 0 }, "back");
        await Keep(b, []);
        var turn = clients.Single(c => c.Active);
        var other = clients.Single(c => !c.Active);
        var before = Data.Encode(turn.State);
        await Skip(other);
        await Skip(turn, 0);
        await Send(turn, new Play(turn.Room, turn.Revision, other.State.Board.Hand[0].Uid, 0));
        await Send(turn, new Play(turn.Room, turn.Revision, turn.State.Board.Hand[0].Uid, 0, 999));
        await Keep(turn, []);
        await Send(turn, new Pick(turn.Room, turn.Revision, ""));
        Assert(turn.Revision == 1 && Data.Encode(turn.State).SequenceEqual(before), "turn, revision, move and seat guards");
        await Send(turn, new Leave());
        Assert(turn.Peer.Room != null, "cannot leave active room");
        await Send(turn, new Resign(turn.Room));
        Assert(turn.Cause == "resign" && turn.Revision == 2 && turn.State.Winner == 1
            && other.State.Winner == 0, "resignation");
        Assert(turn.Stage.Bands == null, "no reveal on concession");
        await Send(turn, new Leave());
        Assert(turn.Last is Ready && (await Join(turn.Token)).Last is Ready, "retire token");
        Advance(settings.ResultSeconds);
        Assert(other.Peer.Room == null && (await Join(other.Token)).Last is Ready, "retire result");
    }

    async Task Clocks()
    {
        var pair = await Pair(settings with { Strikes = 2 });
        Advance(settings.OpeningSeconds);
        var turn = pair.Single(c => c.Active);
        Assert(!turn.State.Board.Opening && turn.Revision == 1, "automatic keep");
        Advance(settings.TurnSeconds);
        Assert(!turn.Active && turn.Revision == 2, "automatic pass");
        await Skip(pair.Single(c => c.Active));
        Advance(settings.TurnSeconds);
        Assert(turn.Cause == "timeout" && turn.State.Winner == 1, "second missed turn");
        pair = await Pair();
        Advance(settings.MatchSeconds);
        Assert(pair[0].Cause == "expired" && pair[0].State.Winner < 0, "match time limit");
        pair = await Pair(settings with { MoveLimit = 1 });
        Advance(settings.OpeningSeconds);
        Assert(pair[0].Cause == "expired", "revision cap");
        pair = await Pair();
        Advance(settings.OpeningSeconds);
        turn = pair.Single(c => c.Active);
        for (int i = 0; i < 2 * content.Book.Rules.SoloRound && turn.State.Offers.Length == 0; i++)
        {
            await Skip(turn);
            turn = pair.Single(c => c.Active);
        }
        var rev = turn.Revision;
        Assert(turn.State.Offers.Length > 0, "talent offer");
        Advance(settings.TurnSeconds);
        Assert(!turn.Active && turn.Revision == rev + 2, "timeout resolves choice and passes");
    }

    async Task Away()
    {
        var pair = await Pair();
        var seat = pair[1];
        var replacement = await Join(seat.Token);
        Assert(seat.Closed && replacement.Room == pair[0].Room, "replace live socket");
        _lobby.Disconnect(seat.Peer, _now);
        Assert(replacement.Peer.Room != null, "old disconnect cannot evict replacement");
        _lobby.Disconnect(replacement.Peer, _now);
        Advance(settings.ReconnectSeconds);
        Assert(pair[0].Cause == "left" && pair[0].State.Winner == 0, "grace expired");
        var late = await Join(seat.Token);
        Assert(late.Cause == "left" && late.State.Winner == 1, "late result");
        Advance(settings.ResultSeconds);
        Assert((await Join(seat.Token)).Last is Ready, "expired session");
    }

    async Task Identity()
    {
        Assert((await Join(account: "guest")).Last is Refusal { Code: "identity" }, "unknown provider");
        _lobby = new Lobby(settings, content, new Account(), meter);
        var a = await Join(account: "a");
        await Enter(a, "rush");
        await Enter(await Join(account: "b"), "late");
        Assert((await Join(a.Token, "b")).Last is Ready && !a.Closed, "wrong owner");
        Assert((await Join(a.Token, "a")).Room == a.Room && a.Closed, "verified owner");
    }

    async Task Editions()
    {
        var pair = await Pair();
        var waiting = await Join();
        await Enter(waiting, "rush");
        var idle = await Join();
        var next = new Catalog(content.Book.Rules with { Goal = 87 }, content.Book.Cards, content.Presets, content.Shop);
        _lobby.Replace(next);
        Assert(waiting.Peer.Closing && waiting.Last is Refusal { Code: "version" }, "drain stale queue");
        await Enter(idle, "late");
        Assert(idle.Peer.Closing, "retire stale lobby");
        Assert((await Join()).Peer.Closing, "old handshake");
        var old = pair[0];
        Assert((await Join(old.Token, build: next.Signature)).Peer.Closing && !old.Closed, "new cannot take old seat");
        var same = await Join(old.Token);
        Assert(same.Room == old.Room && same.Peer.Room!.Build == content.Signature, "pinned reconnect");
        Advance(settings.OpeningSeconds);
        Assert(same.Revision == 1, "previous edition still plays");
        var fresh = await Join(build: next.Signature);
        await Enter(fresh, "rush");
        await Enter(await Join(build: next.Signature), "late");
        Assert(fresh.Peer.Room!.Build == next.Signature, "new rooms use new edition");
    }

    async Task Upgrade()
    {
        var pair = await Pair();
        var waiting = await Join();
        await Enter(waiting, "rush");
        Assert(!_lobby.Drain(true) && waiting.Last is Ready { Reason: "busy" }, "suspend queue");
        await Enter(waiting, "rush");
        Assert(waiting.Last is Refusal { Code: "busy" }, "suspend new matches");
        var a = await Join(pair[0].Token);
        Assert(a.Room == pair[0].Room, "reconnect during upgrade");
        await Send(a, new Resign(a.Room));
        await Send(a, new Leave());
        Assert(!_lobby.Drain(true), "keep late seat");
        await Send(pair[1], new Leave());
        _lobby.Tick(_now);
        Assert(_lobby.Drain(true), "drained after both leave");
        _lobby.Drain(false);
        await Enter(waiting, "rush");
        Assert(waiting.Last is Waiting, "resume after cancelled upgrade");
    }

    async Task ConcurrentPlay()
    {
        var pair = await Pair();
        await Task.WhenAll(pair.Select(c => Task.Run(async () => await Keep(c, [], 0))));
        Assert(pair.All(c => c.Revision == 1), "simultaneous redraw");
        var turn = pair.Single(c => c.Active);
        await Task.WhenAll(Enumerable.Range(0, 12).Select(_ => Task.Run(async () => await Skip(turn, 1))));
        Assert(pair.All(c => c.Revision == 2), "one transition per revision");
    }

    async Task SlowConsumer()
    {
        var (roomEnds, resumes) = (0L, 0L);
        using var listener = new MeterListener();
        listener.InstrumentPublished = (instrument, callbacks) =>
        {
            if (instrument.Meter == meter) callbacks.EnableMeasurementEvents(instrument);
        };
        listener.SetMeasurementEventCallback<long>((instrument, count, _, _) =>
        {
            if (instrument.Name == "room.end") roomEnds += count;
            if (instrument.Name == "seat.resume") resumes += count;
        });
        listener.Start();
        var pair = await Pair();
        var slow = pair[0];
        var other = pair[1];
        var waiting = await Join();
        await Enter(waiting, "late");
        Assert(_lobby.Occupancy == (1, 1), "occupancy by room and queue");
        slow.Saturated = true;
        await Keep(slow, [0]);
        Assert(slow.Closed && !other.Closed, "only a stalled socket is aborted");
        _lobby.Disconnect(slow.Peer, _now);
        var returned = await Join(slow.Token);
        Assert(resumes == 1 && returned.Stage.Held, "redraw survives a lost acknowledgement");
        await Keep(other, []);
        Assert(returned.Revision == 1 && other.Revision == 1, "both seats progress after recovery");
        await Send(returned, new Resign(returned.Room));
        await Send(other, new Sync(other.Room));
        Assert(roomEnds == 1, "resync does not repeat settlement");
        var partner = await Join();
        await Enter(partner, "rush");
        Assert(_lobby.Occupancy == (2, 0) && waiting.Room != other.Room, "unrelated queue continues");
    }
}
