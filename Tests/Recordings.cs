using System.Security.Cryptography;
using System.Text.Json;
using Encore.Rules;

static class Recordings
{
    // These digests are from the GDScript engine at 0cba515, including each seat's intermediate frames.
    public static void Check(RuleBook book, string path)
    {
        var source = Data.Read<Dictionary<string, Recording>>(File.ReadAllText(Path.Combine(path, "feature.json")));
        var expected = Data.Read<Dictionary<string, string>>(File.ReadAllText(
            Path.Combine(AppContext.BaseDirectory, "Fixtures", "recordings.json")));
        if (source.Count != expected.Count) throw new Exception("Missing recording");
        var engine = new MatchEngine(book);
        int steps = 0;
        foreach (var (key, recording) in source)
        {
            if (!recording.Acceptable(book)) throw new Exception($"Header mismatch {key}");
            var state = recording.Begin(book);
            using var hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
            for (int n = -1; n < recording.Moves.Count; n++)
            {
                IReadOnlyList<Frame> events = [];
                if (n >= 0)
                {
                    var result = engine.Submit(state, recording.Moves[n], true)
                        ?? throw new Exception($"Rejected {key} move {n}");
                    events = result.Frames;
                    steps++;
                }
                var row = new
                {
                    key,
                    n,
                    state,
                    events,
                    choices = engine.Actions.Choices(state),
                    views = new[] { Audience.ForSeat(state, 0), Audience.ForSeat(state, 1) },
                    frames = new[] { Audience.Frames(events, 0), Audience.Frames(events, 1) }
                };
                using var canonical = new MemoryStream();
                using (var json = new Utf8JsonWriter(canonical))
                    Sorted(json, JsonSerializer.SerializeToElement(row, Data.Json));
                hash.AppendData(canonical.GetBuffer(), 0, (int)canonical.Length);
            }
            var history = new List<Table>();
            if (recording.Restore(engine, history: history) is not { } restored ||
                history.Count != recording.Moves.Count || Data.Write(restored) != Data.Write(state))
                throw new Exception("Restore " + key);
            var other = recording.ForSeat(1).Restore(engine);
            if (other == null || Data.Write(Audience.ForSeat(other, 0)) != Data.Write(Audience.ForSeat(state, 1)))
                throw new Exception("Restore seat " + key);
            if (Convert.ToHexStringLower(hash.GetHashAndReset()) != expected[key])
                throw new Exception($"State, frame or choice mismatch in {key}");
        }
        Console.WriteLine($"PASS {source.Count} recordings, {steps} moves, both seats and every frame");
    }

    static void Sorted(Utf8JsonWriter writer, JsonElement item)
    {
        switch (item.ValueKind)
        {
            case JsonValueKind.Object:
                writer.WriteStartObject();
                foreach (var p in item.EnumerateObject().OrderBy(p => p.Name, StringComparer.Ordinal))
                {
                    writer.WritePropertyName(p.Name);
                    Sorted(writer, p.Value);
                }
                writer.WriteEndObject();
                break;
            case JsonValueKind.Array:
                writer.WriteStartArray();
                foreach (var value in item.EnumerateArray()) Sorted(writer, value);
                writer.WriteEndArray();
                break;
            default:
                item.WriteTo(writer);
                break;
        }
    }
}
