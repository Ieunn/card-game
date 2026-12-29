using System.Text.Json;
using Encore.Shared;
using Godot;
using GArray = Godot.Collections.Array;
using Map = Godot.Collections.Dictionary;

namespace Encore.GodotHost;

// Once at content activation. Per-action state uses direct, typed projections.
internal static class ColdData
{
    public static Variant Export<T>(T value) => Pack(JsonSerializer.SerializeToElement(value, Data.Json));

    static Variant Pack(JsonElement element)
    {
        switch (element.ValueKind)
        {
            case JsonValueKind.Object:
                var map = new Map();
                foreach (var p in element.EnumerateObject()) map[p.Name] = Pack(p.Value);
                return map;
            case JsonValueKind.Array:
                var items = new GArray();
                items.Resize(element.GetArrayLength());
                int i = 0;
                foreach (var item in element.EnumerateArray()) items[i++] = Pack(item);
                return items;
            case JsonValueKind.Number:
                if (element.TryGetInt64(out var number)) return number;
                return element.GetDouble();
            case JsonValueKind.True: case JsonValueKind.False: return element.GetBoolean();
            case JsonValueKind.String: return element.GetString()!;
            default: return default;
        }
    }
}
