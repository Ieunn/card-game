using System.Diagnostics;
using System.Diagnostics.Metrics;
using Encore.Server;
using Encore.Matches;
using Encore.Client;
using Encore.Rules;
using Encore.Shared;

// Run in Release with --bench. No machine-specific timing thresholds in gameplay tests.
internal sealed class Benchmarks(ClientContent content)
{
    readonly MatchEngine _engine = new(content.Catalog.Book);

    sealed class Samples(string name)
    {
        readonly List<double> _time = [];
        readonly List<long> _allocated = [];

        public void Add(long start, long end, long allocated)
        {
            _time.Add((end - start) * 1e6 / Stopwatch.Frequency);
            _allocated.Add(allocated);
        }

        public void Print()
        {
            _time.Sort();
            _allocated.Sort();
            double Percentile(double p) => _time[(int)Math.Ceiling(p * _time.Count) - 1];
            Console.WriteLine($"BENCH {name} n={_time.Count} p50={Percentile(.5):F2}us p95={Percentile(.95):F2}us"
                + $" mean={_time.Average():F2}us alloc={_allocated.Average():F0}B median={_allocated[(_allocated.Count - 1) / 2]}B");
        }
    }

    public void Server()
    {
        var random = new Random(117);
        var sets = content.Catalog.Presets.Values.ToArray();
        var play = new Samples("resolve + project");
        var encode = new Samples("encode both seats");
        var total = new Samples("action through wire");
        var read = new Samples("read one state");
        var sizes = new List<int>();
        var counts = new List<int>();
        for (int i = 0; i < 144; i++)
        {
            Band[] bands = [sets[i % sets.Length], sets[(3 * i + 1) % sets.Length]];
            var t = Deal.New(_engine.Book, i + 1, bands, i % 2);
            var left = new Audience(_engine, bands, 0);
            var right = new Audience(_engine, bands, 1);
            Observe capture = left.Capture;
            capture += right.Capture;
            for (int rev = 1; rev <= 120 && t.Winner < 0; rev++)
            {
                Move move;
                if (t.Opening) move = new Move.Open([], []);
                else
                {
                    var options = _engine.Actions.Choices(t);
                    int limit = options.Count > 1 && options[^1] is Move.Pass ? options.Count - 1 : options.Count;
                    move = options[random.Next(limit)];
                }
                long startBytes = GC.GetAllocatedBytesForCurrentThread();
                long start = Stopwatch.GetTimestamp();
                _engine.Submit(t, move, capture);
                var a = Message(left.View(t), left.TakeFrames(), rev, move.Kind);
                var b = Message(right.View(t), right.TakeFrames(), rev, move.Kind);
                long projected = Stopwatch.GetTimestamp();
                long viewBytes = GC.GetAllocatedBytesForCurrentThread();
                var x = Wire.Encode(a);
                var y = Wire.Encode(b);
                long end = Stopwatch.GetTimestamp();
                long endBytes = GC.GetAllocatedBytesForCurrentThread();
                _ = Wire.ReadResponse(x);
                long readAt = Stopwatch.GetTimestamp();
                long readBytes = GC.GetAllocatedBytesForCurrentThread();
                if (i < 16) continue;
                read.Add(end, readAt, readBytes - endBytes);
                play.Add(start, projected, viewBytes - startBytes);
                encode.Add(projected, end, endBytes - viewBytes);
                total.Add(start, end, endBytes - startBytes);
                sizes.Add(x.Length);
                sizes.Add(y.Length);
                counts.Add(a.Frames.Length);
            }
        }
        play.Print();
        encode.Print();
        total.Print();
        read.Print();
        sizes.Sort();
        Console.WriteLine($"BENCH payload mean both={2 * sizes.Average():F0}B one p95={sizes[(int)(sizes.Count * .95)]}B"
            + $" max={sizes[^1]}B frames={counts.Average():F2}");
    }

    static StageMessage Message(Snapshot view, Frame[] frames, int rev, string move) =>
        new("01234567890123456789", rev, view, 70000, true, "", 0, move, frames,
            "012345678901234567890123456789012345678901234567");

    public void Practice()
    {
        var presets = content.Catalog.Presets;
        var high = Deal.New(_engine.Book, 151, [presets["rush"], presets["curtain"]], 0);
        _engine.Submit(high, new Move.Open([], []));
        high.Stage.Clear();
        high.Hands[0].Clear();
        foreach (string id in "duck gecko peach fox".Split()) Stage.Place(high, high.Make(id));
        foreach (string id in "star cherry frog bird bandit dots koi fawn".Split()) high.Hands[0].Add(high.Make(id));
        high.Beats = 5;
        Console.WriteLine($"BENCH practice {_engine.Actions.Choices(high).Count} candidates");
        foreach (var (name, level) in content.Practice.Rivals)
        {
            var samples = new Samples(name);
            for (int i = 0; i < 112; i++)
            {
                var dice = new Random(6872 + i);
                long before = GC.GetAllocatedBytesForCurrentThread();
                var start = Stopwatch.GetTimestamp();
                new Coach(_engine, content.Practice, dice).Choose(Coach.Sample(high), level);
                long end = Stopwatch.GetTimestamp();
                if (i >= 12) samples.Add(start, end, GC.GetAllocatedBytesForCurrentThread() - before);
            }
            samples.Print();
        }
    }

    public void Save()
    {
        var player = new Player(content);
        new PracticeRoom(content, player).Start(false, 151).Keep([]);
        var path = Path.Combine(Path.GetTempPath(), Path.GetRandomFileName());
        var submit = new Samples("save submission");
        using (var store = new ProfileStore(path))
        {
            for (int i = 0; i < 220; i++)
            {
                long before = GC.GetAllocatedBytesForCurrentThread();
                long start = Stopwatch.GetTimestamp();
                store.Save(player.Snapshot());
                long end = Stopwatch.GetTimestamp();
                if (i >= 20) submit.Add(start, end, GC.GetAllocatedBytesForCurrentThread() - before);
            }
        }
        Console.WriteLine($"BENCH profile {new FileInfo(path).Length}B after writer flush");
        File.Delete(path);
        submit.Print();
    }

    sealed class Receiver : IOutbound
    {
        public int Revision { get; private set; } = -1;
        public bool TryWrite(Response packet)
        {
            _ = Wire.Encode(packet);
            if (packet is StageMessage stage) Revision = stage.Rev;
            return true;
        }

        public void Abort() => throw new InvalidOperationException("Unexpected socket failure");
    }

    public async Task Clock()
    {
        var config = Data.Load<ServerSettings>(AppContext.BaseDirectory, "server");
        var limits = config.Matches;
        var idle = new Samples("idle tick");
        var redraw = new Samples("simultaneous opening");
        var turn = new Samples("simultaneous timeout");
        var rooms = Math.Min(config.MaxClients / 2, limits.MaxRooms);
        using var meter = new Meter("Encore.Bench");
        Console.WriteLine($"BENCH {rooms} rooms, two in-memory receivers per room, with encoding");
        for (int group = 0; group < 32; group++)
        {
            var lobby = new Lobby(limits, content.Catalog, new GuestIdentity(), meter);
            var clients = new Receiver[2 * rooms];
            for (int i = 0; i < clients.Length; i++)
            {
                var receiver = clients[i] = new();
                var peer = new Peer(receiver);
                await lobby.Accept(peer, new Hello(content.Catalog.Signature, "guest", ""), 0);
                await lobby.Accept(peer, new Enqueue(content.Catalog.Presets[i % 2 == 0 ? "rush" : "curtain"], []), 0);
            }

            void Tick(long now, int revision, Samples samples)
            {
                long before = GC.GetAllocatedBytesForCurrentThread();
                long start = Stopwatch.GetTimestamp();
                lobby.Tick(now);
                long end = Stopwatch.GetTimestamp();
                if (group >= 4) samples.Add(start, end, GC.GetAllocatedBytesForCurrentThread() - before);
                if (clients.Any(c => c.Revision != revision)) throw new Exception("Missed room deadline");
            }

            for (int n = 0; n < 20; n++) Tick(n, 0, idle);
            Tick(1000L * limits.OpeningSeconds, 1, redraw);
            Tick(1000L * (limits.OpeningSeconds + limits.TurnSeconds), 2, turn);
        }
        idle.Print();
        redraw.Print();
        turn.Print();
    }
}
