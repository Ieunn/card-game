using System.Text.Json;
using System.Text.Json.Nodes;
using Encore.Rules;
using Encore.Server;

internal sealed class Protocol(ServerSettings settings, Content content)
{
    sealed class Account : IIdentityVerifier
    {
        public ValueTask<string?> VerifyAsync(string provider, JsonElement proof, CancellationToken cancel) =>
            ValueTask.FromResult(provider == "account" ? proof.GetProperty("id").GetString() : null);
    }

    sealed class Client : IOutbound
    {
        public Peer Peer { get; }
        public bool Closed { get; private set; }
        public int Count { get; private set; }
        public JsonElement Last { get; private set; }
        public JsonElement Stage { get; private set; }
        public JsonElement State => Stage.GetProperty("state");
        public string Kind => Last.GetProperty("kind").GetString()!;
        public string Token => Stage.GetProperty("key").GetString()!;
        public string Room => Stage.GetProperty("room").GetString()!;
        public int Revision => Stage.GetProperty("rev").GetInt32();
        public bool Active => State.GetProperty("side").GetInt32() == 0;
        public string Cause => Stage.GetProperty("cause").GetString()!;

        public Client() => Peer = new Peer(this);
        public void Abort() => Closed = true;
        public bool TryWrite(byte[] message)
        {
            if (Closed) return false;
            Count++;
            Last = JsonSerializer.Deserialize<JsonElement>(message);
            if (Kind == "stage") Stage = Last;
            return true;
        }
    }

    const long Start = 401;
    long _now = Start;
    int _checks;
    Lobby _lobby = new(settings, content, new GuestIdentity());

    public static async Task Check(string path)
    {
        var settings = Data.Read<ServerSettings>(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "server.json")));
        settings.Validate();
        var tests = new Protocol(settings, Content.Load(path));
        await tests.Queue();
        await tests.Seats();
        await tests.Clocks();
        await tests.Away();
        await tests.Identity();
        await tests.Editions(path);
        await tests.ConcurrentPlay();
        await tests.Upgrade();
        Console.WriteLine($"PASS server {tests._checks} protocol checks");
    }

    void Assert(bool ok, string name)
    {
        if (!ok) throw new Exception("Server: " + name);
        _checks++;
    }

    ValueTask Send(Client client, object packet) =>
        _lobby.Accept(client.Peer, Wire.Read(Wire.Encode(packet))!, _now);

    async Task<Client> Join(string token = "", string? account = null, string? build = null)
    {
        var c = new Client();
        await Send(c, new
        {
            kind = "hello",
            provider = account == null ? "guest" : "account",
            auth = new { id = account },
            protocol = Wire.Protocol,
            build = build ?? content.Book.Signature,
            resume = token
        });
        return c;
    }

    ValueTask Enqueue(Client client, string set) => Send(client, new { kind = "queue", band = content.Book.Presets[set] });
    ValueTask Act(Client c, object[] move, int? at = null) =>
        Send(c, new { kind = "act", room = c.Room, rev = at ?? c.Revision, move });

    async Task<Client[]> Pair(ServerSettings? limits = null)
    {
        _lobby = new Lobby(limits ?? settings, content, new GuestIdentity());
        _now = Start;
        var a = await Join();
        var b = await Join();
        await Enqueue(a, "rush");
        await Enqueue(b, "late");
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
            Assert(Wire.Read(System.Text.Encoding.UTF8.GetBytes(text)) == null, "invalid packet " + text);
        Assert(Wire.Read(new byte[Wire.InputLimit + 1]) == null, "size cap");
        var a = await Join();
        Assert(a.Kind == "ready", "ready");
        await Enqueue(a, "session");
        await Enqueue(a, "rush");
        Assert(a.Kind == "waiting" && a.Count == 2, "duplicate queue");
        Advance(settings.QueueSeconds);
        Assert(a.Kind == "ready" && a.Last.GetProperty("reason").GetString() == "nobody", "queue timeout");
        await Enqueue(a, "rush");
        await Send(a, new { kind = "cancel" });
        Assert(a.Kind == "ready", "cancel");
        var band = content.Book.Presets["rush"];
        string[] illegal = [.. band.Cards];
        illegal[3] = illegal[0];
        foreach (object item in new object[] { band with { Cards = illegal }, new { lead = "summer", cards = "bad" },
                     new { lead = "summer", cards = new string?[band.Cards.Length] }, new { lead = "summer" }, false })
        {
            await Send(a, new { kind = "queue", band = item });
            Assert(a.Last.GetProperty("code").GetString() == "deck", "malformed or illegal deck");
        }
        var safe = content.PublicBand(band with
        {
            Name = "ignored",
            Preset = "late",
            Style = new() { ["outfit"] = "night", ["sleeve"] = "night", ["extra"] = "unknown" }
        })!;
        Assert(safe.Style!.Count == 1 && safe.Style["outfit"] == "night" && safe.Name == null
            && safe.Preset == "rush", "untrusted metadata stripped");
        await Enqueue(a, "rush");
        _lobby.Disconnect(a.Peer, _now);
        var b = await Join();
        await Enqueue(b, "rush");
        Assert(b.Kind == "waiting", "disconnect removed ticket");
        await Pair(settings with { MaxRooms = 1 });
        var full = await Join();
        await Enqueue(full, "rush");
        Assert(full.Last.GetProperty("code").GetString() == "busy", "room limit");
    }

    async Task Seats()
    {
        var clients = await Pair();
        var old = clients[0];
        var b = clients[1];
        var hand = old.State.GetProperty("hands")[0];
        await Act(old, ["open", new[] { 1, 1 }]);
        Assert(!old.Last.GetProperty("held").GetBoolean(), "duplicate redraw");
        await Act(old, ["open", new[] { 0 }]);
        await Act(old, ["open", new[] { 2 }]);
        Assert(old.Revision == 0 && old.Last.GetProperty("held").GetBoolean(), "only one redraw");
        _lobby.Disconnect(old.Peer, _now);
        Assert(b.Kind == "presence" && b.Last.GetProperty("away_ms").GetInt64() > 0, "absence");
        var a = clients[0] = await Join(old.Token);
        Assert(a.Last.GetProperty("held").GetBoolean() && JsonElement.DeepEquals(a.State.GetProperty("hands")[0], hand),
            "restore redraw");
        Assert(!a.Last.TryGetProperty("replay", out _) && !a.State.TryGetProperty("lists", out _), "hidden recording");
        Assert(b.Last.GetProperty("away_ms").GetInt64() == 0, "back");
        await Act(b, ["open", Array.Empty<int>()]);
        var turn = clients.Single(c => c.Active);
        var other = clients.Single(c => !c.Active);
        var before = turn.State;
        await Act(other, ["pass"]);
        await Act(turn, ["pass"], 0);
        await Act(turn, ["play", other.State.GetProperty("hands")[0][0].GetProperty("uid"), 0]);
        await Act(turn, ["play", turn.State.GetProperty("hands")[0][0].GetProperty("uid"), 0, 999]);
        await Act(turn, ["open", Array.Empty<int>(), Array.Empty<int>()]);
        await Act(turn, ["pick", ""]);
        Assert(turn.Revision == 1 && JsonElement.DeepEquals(turn.State, before), "turn, revision, move and seat guards");
        await Send(turn, new { kind = "leave" });
        Assert(turn.Peer.Room != null, "cannot leave active room");
        await Send(turn, new { kind = "resign", room = turn.Room });
        Assert(turn.Cause == "resign" && turn.Revision == 2 && turn.State.GetProperty("winner").GetInt32() == 1
            && other.State.GetProperty("winner").GetInt32() == 0, "resignation");
        Assert(!turn.Stage.TryGetProperty("replay", out _), "no reveal on concession");
        await Send(turn, new { kind = "leave" });
        Assert(turn.Kind == "ready" && (await Join(turn.Token)).Kind == "ready", "retire token");
        Advance(settings.ResultSeconds);
        Assert(other.Peer.Room == null && (await Join(other.Token)).Kind == "ready", "retire result");
    }

    async Task Clocks()
    {
        var pair = await Pair(settings with { Strikes = 2 });
        Advance(settings.OpeningSeconds);
        var turn = pair.Single(c => c.Active);
        Assert(!turn.State.GetProperty("opening").GetBoolean() && turn.Revision == 1, "automatic keep");
        Advance(settings.TurnSeconds);
        Assert(!turn.Active && turn.Revision == 2, "automatic pass");
        await Act(pair.Single(c => c.Active), ["pass"]);
        Advance(settings.TurnSeconds);
        Assert(turn.Cause == "timeout" && turn.State.GetProperty("winner").GetInt32() == 1, "second missed turn");
        pair = await Pair();
        Advance(settings.MatchSeconds);
        Assert(pair[0].Cause == "expired" && pair[0].State.GetProperty("winner").GetInt32() < 0, "match time limit");
        pair = await Pair(settings with { MoveLimit = 1 });
        Advance(settings.OpeningSeconds);
        Assert(pair[0].Cause == "expired", "revision cap");
        pair = await Pair();
        Advance(settings.OpeningSeconds);
        turn = pair.Single(c => c.Active);
        for (int i = 0; i < 2 * content.Book.Rules.SoloRound && turn.State.GetProperty("offers").GetArrayLength() == 0; i++)
        {
            await Act(turn, ["pass"]);
            turn = pair.Single(c => c.Active);
        }
        var rev = turn.Revision;
        Assert(turn.State.GetProperty("offers").GetArrayLength() > 0, "talent offer");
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
        Assert(pair[0].Cause == "left" && pair[0].State.GetProperty("winner").GetInt32() == 0, "grace expired");
        var late = await Join(seat.Token);
        Assert(late.Cause == "left" && late.State.GetProperty("winner").GetInt32() == 1, "late result");
        Advance(settings.ResultSeconds);
        Assert((await Join(seat.Token)).Kind == "ready", "expired session");
    }

    async Task Identity()
    {
        Assert((await Join(account: "guest")).Last.GetProperty("code").GetString() == "identity", "unknown provider");
        _lobby = new Lobby(settings, content, new Account());
        var a = await Join(account: "a");
        await Enqueue(a, "rush");
        await Enqueue(await Join(account: "b"), "late");
        Assert((await Join(a.Token, "b")).Kind == "ready" && !a.Closed, "wrong owner");
        Assert((await Join(a.Token, "a")).Room == a.Room && a.Closed, "verified owner");
    }

    async Task Editions(string path)
    {
        var pair = await Pair();
        var waiting = await Join();
        await Enqueue(waiting, "rush");
        var idle = await Join();
        string Read(string name) => File.ReadAllText(Path.Combine(path, name + ".json"));
        var show = JsonNode.Parse(Read("show"))!;
        show["goal"] = 87;
        var next = new RuleBook(Read("cards"), show.ToJsonString(), Read("sets"));
        _lobby.Replace(content with { Book = next });
        Assert(waiting.Peer.Closing && waiting.Last.GetProperty("code").GetString() == "version", "drain stale queue");
        await Enqueue(idle, "late");
        Assert(idle.Peer.Closing, "retire stale lobby");
        Assert((await Join()).Peer.Closing, "old handshake");
        var old = pair[0];
        Assert((await Join(old.Token, build: next.Signature)).Peer.Closing && !old.Closed, "new cannot take old seat");
        var same = await Join(old.Token);
        Assert(same.Room == old.Room && same.Peer.Room!.Build == content.Book.Signature, "pinned reconnect");
        Advance(settings.OpeningSeconds);
        Assert(same.Revision == 1, "previous edition still plays");
        var fresh = await Join(build: next.Signature);
        await Enqueue(fresh, "rush");
        await Enqueue(await Join(build: next.Signature), "late");
        Assert(fresh.Peer.Room!.Build == next.Signature, "new rooms use new edition");
    }

    async Task Upgrade()
    {
        var pair = await Pair();
        var waiting = await Join();
        await Enqueue(waiting, "rush");
        Assert(!_lobby.Drain(true) && waiting.Last.GetProperty("reason").GetString() == "busy", "suspend queue");
        await Enqueue(waiting, "rush");
        Assert(waiting.Last.GetProperty("code").GetString() == "busy", "suspend new matches");
        var a = await Join(pair[0].Token);
        Assert(a.Room == pair[0].Room, "reconnect during upgrade");
        await Send(a, new { kind = "resign", room = a.Room });
        await Send(a, new { kind = "leave" });
        Assert(!_lobby.Drain(true), "keep late seat");
        await Send(pair[1], new { kind = "leave" });
        _lobby.Tick(_now);
        Assert(_lobby.Drain(true), "drained after both leave");
        _lobby.Drain(false);
        await Enqueue(waiting, "rush");
        Assert(waiting.Kind == "waiting", "resume after cancelled upgrade");
    }

    async Task ConcurrentPlay()
    {
        var pair = await Pair();
        await Task.WhenAll(pair.Select(c => Task.Run(async () => await Act(c, ["open", Array.Empty<int>()], 0))));
        Assert(pair.All(c => c.Revision == 1), "simultaneous redraw");
        var turn = pair.Single(c => c.Active);
        await Task.WhenAll(Enumerable.Range(0, 12).Select(_ => Task.Run(async () => await Act(turn, ["pass"], 1))));
        Assert(pair.All(c => c.Revision == 2), "one transition per revision");
    }
}
