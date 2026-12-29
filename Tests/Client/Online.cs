using Encore.Client;
using Encore.Rules;
using Encore.Shared;

internal sealed partial class ClientTests
{
    sealed class Loopback : ITransport
    {
        public List<Request> Sent { get; } = [];
        public Queue<Response> Incoming { get; } = [];
        public TransportState Status { get; set; } = TransportState.Open;
        public TransportState Start(OnlineSettings settings) => Status;
        public TransportState Poll() => Status;
        public Response? Receive() => Incoming.TryDequeue(out var next) ? next : null;
        public bool Send(Request request)
        {
            Sent.Add(request);
            return true;
        }
        public void Dispose() { }
    }

    void Online(string folder)
    {
        var settings = Data.Load<OnlineSettings>(root, "online") with { Provider = "test" };
        var cache = new SeatCache(Path.Combine(folder, "seat.json"), settings);
        var player = new Player(_content);
        var first = new PracticeRoom(_content, player).Start(false, 7).State;
        var stage = new StageMessage("room", 4, first, 1000, false, "", 0, "", [], "seat");
        var signature = _content.Catalog.Signature;

        var port = new Loopback();
        using var link = new Gateway(settings, () => port, cache, signature, "base", proof: () => "account");
        var online = new Matchmaking(player, link, 4);
        string notice = "";
        online.Problem += code => notice = code;
        link.Pump(0);
        link.Pump(1);
        Expect(port.Sent[0] is Hello { Provider: "test", Proof: "account" }, "credentials adapter");
        port.Incoming.Enqueue(new Ready());
        link.Pump(2);
        online.Queue();
        port.Incoming.Enqueue(new Waiting());
        port.Incoming.Enqueue(new Ready("nobody"));
        link.Pump(3);
        Expect(link is { State: LinkState.Ready, Idle: true } && notice == "nobody", "no requeue on timeout");
        online.Queue();
        port.Incoming.Enqueue(stage);
        link.Pump(4);
        var room = online.Match!;
        Expect(room.Keep([0]) && !room.Keep([0]), "one request per revision");
        Expect(cache.Read() is { Release: "base", Key: "seat" }, "cached seat");
        port.Status = TransportState.Closed;
        link.Pump(5);
        Expect(link is { Idle: false, State: LinkState.Returning } && cache.Read() != null, "transient return");
        port.Status = TransportState.Open;
        link.Pump(2000);
        port.Incoming.Enqueue(stage with { Held = true });
        link.Pump(2001);
        Expect(port.Sent[^1] is Hello { Resume: "seat" } && room.Interrupt, "resume token and forced reset");
        room.TakeTurn();
        Expect(room.Held && !room.Human && !link.Pending, "same revision redraw acknowledged");
        port.Incoming.Enqueue(stage with { Rev = 3 });
        link.Pump(2002);
        Expect(room.Backlog == 0, "stale message");
        port.Incoming.Enqueue(stage with { Rev = 5, Move = "open", State = first with { Board = first.Board with { Opening = false } } });
        link.Pump(2003);
        room.TakeTurn();
        Expect(room.Play(Move.EndTurn), "pending action before refusal");
        port.Status = TransportState.Closed;
        link.Pump(2004);
        port.Status = TransportState.Open;
        link.Pump(4000);
        port.Incoming.Enqueue(new Refusal("version"));
        link.Pump(4001);
        room.TakeTurn();
        online.Leave();
        Expect(link is { State: LinkState.Version, Room: null, Idle: true, Pending: false, Revision: -1 }
            && room.Cause == "version" && cache.Read() == null, "terminal version refusal releases seat");

        var releases = new Releases(folder);
        string dest = Path.Combine(folder, "releases", "next");
        foreach (var group in new[] { "client", "shared" })
        {
            Directory.CreateDirectory(Path.Combine(dest, group));
            foreach (var file in Directory.GetFiles(Path.Combine(root, group), "*.json"))
                File.Copy(file, Path.Combine(dest, group, Path.GetFileName(file)));
        }
        File.WriteAllBytes(Path.Combine(folder, "active.json"), Data.Encode(new Release("next")));
        Expect(link.Idle && releases.Poll(_content, 2)!.Release.Revision == "next", "home activates next release");

        cache.Write("prior", "base");
        using var bad = new Gateway(settings, () => port, cache, signature, "base", "prior");
        Expect(bad is { State: LinkState.Config, Idle: true } && cache.Read() == null,
            "missing credentials release a saved seat");
        using var denied = new Gateway(settings, () => port, cache, signature, "base", proof: () => "account");
        denied.Pump(0);
        port.Incoming.Enqueue(stage);
        port.Incoming.Enqueue(new Refusal("identity"));
        denied.Pump(1);
        Expect(denied is { Idle: true, State: LinkState.Identity } && cache.Read() == null, "identity refusal");

        var feed = new Loopback();
        using var final = new Gateway(settings, () => feed, cache, signature, "base", proof: () => "account");
        var inbox = new Matchmaking(player, final, 2);
        final.Pump(0);
        feed.Incoming.Enqueue(stage);
        for (int rev = 5; rev <= 7; rev++) feed.Incoming.Enqueue(stage with { Rev = rev, Move = "play" });
        final.Pump(1);
        var delayed = inbox.Match!;
        Expect(delayed is { Interrupt: true, Backlog: 1 }, "collapse excess backlog into one new board");
        delayed.TakeTurn();
        var result = stage with { Rev = 8, Move = "play", Cause = "score", State = first with { Winner = 0 } };
        feed.Incoming.Enqueue(result);
        feed.Incoming.Enqueue(result);
        feed.Incoming.Enqueue(new Refusal("version"));
        final.Pump(2);
        Expect(delayed.Cause == "" && player.Results is [{ Winner: 0, Online: true }],
            "result recorded once before the last animation");
        delayed.TakeTurn();
        Expect(delayed is { Cause: "score", Backlog: 0 } && player.Results.Count == 1,
            "a terminal refusal cannot overwrite an accepted score");
    }
}
