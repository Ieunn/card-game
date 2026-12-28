using System.Text.Json;
using System.Text.Json.Serialization;

namespace Encore.Rules;

public static class Data
{
    public static readonly JsonSerializerOptions Json = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
        RespectNullableAnnotations = true,
        RespectRequiredConstructorParameters = true,
        AllowDuplicateProperties = false,
        MaxDepth = 32
    };

    public static T Read<T>(string text) where T : class =>
        JsonSerializer.Deserialize<T>(text, Json) ?? throw new JsonException($"Missing {typeof(T).Name}");

    public static string Write<T>(T value) => JsonSerializer.Serialize(value, Json);
}
