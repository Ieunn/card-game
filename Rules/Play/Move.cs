using System.Text.Json;
using System.Text.Json.Serialization;

namespace Encore.Rules;

[JsonConverter(typeof(MoveCodec))]
public abstract record Move(string Kind)
{
    public sealed record Open(int[] Left, int[] Right) : Move("open");
    public sealed record Play(int Uid, int Target = 0, int? Slot = null) : Move("play");
    public sealed record Pick(string Id) : Move("pick");
    public sealed record Pass() : Move("pass");
    public static readonly Pass EndTurn = new();
}

public sealed class MoveCodec : JsonConverter<Move>
{
    public static int[]? Redraw(JsonElement selected)
    {
        if (selected.ValueKind != JsonValueKind.Array || selected.GetArrayLength() > 9) return null;
        int[] indices = new int[selected.GetArrayLength()];
        int i = 0;
        foreach (var v in selected.EnumerateArray())
        {
            if (v.ValueKind != JsonValueKind.Number || !v.TryGetInt32(out indices[i++])) return null;
        }
        return indices;
    }

    public static Move? Parse(JsonElement a)
    {
        if (a.ValueKind != JsonValueKind.Array || a.GetArrayLength() == 0 || a[0].ValueKind != JsonValueKind.String)
            return null;
        var n = a.GetArrayLength();
        return (a[0].GetString(), n) switch
        {
            ("pass", 1) => Move.EndTurn,
            ("pick", 2) when a[1].ValueKind == JsonValueKind.String => new Move.Pick(a[1].GetString()!),
            ("open", 3) when Redraw(a[1]) is { } left && Redraw(a[2]) is { } right => new Move.Open(left, right),
            ("play", 3 or 4) when a[1].ValueKind == JsonValueKind.Number && a[1].TryGetInt32(out var uid)
                && a[2].ValueKind == JsonValueKind.Number && a[2].TryGetInt32(out var target) =>
                n == 3 ? new Move.Play(uid, target)
                : a[3].ValueKind == JsonValueKind.Number && a[3].TryGetInt32(out var slot)
                    ? new Move.Play(uid, target, slot) : null,
            _ => null
        };
    }

    public override Move Read(ref Utf8JsonReader reader, Type type, JsonSerializerOptions options)
    {
        using var doc = JsonDocument.ParseValue(ref reader);
        return Parse(doc.RootElement) ?? throw new JsonException("Invalid move");
    }

    public override void Write(Utf8JsonWriter w, Move value, JsonSerializerOptions options)
    {
        w.WriteStartArray();
        w.WriteStringValue(value.Kind);
        switch (value)
        {
            case Move.Open open:
                JsonSerializer.Serialize(w, open.Left, options);
                JsonSerializer.Serialize(w, open.Right, options);
                break;
            case Move.Pick pick:
                w.WriteStringValue(pick.Id);
                break;
            case Move.Play play:
                w.WriteNumberValue(play.Uid);
                w.WriteNumberValue(play.Target);
                if (play.Slot.HasValue) w.WriteNumberValue(play.Slot.Value);
                break;
        }
        w.WriteEndArray();
    }
}
