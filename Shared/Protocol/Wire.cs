using System.Text.Json;
using System.Text.Json.Serialization;

namespace Encore.Shared;

// Only these message roots cross the wire. The domain table is never a protocol type.
[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.SnakeCaseLower,
    DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    RespectNullableAnnotations = true, RespectRequiredConstructorParameters = true)]
[JsonSerializable(typeof(Request))]
[JsonSerializable(typeof(Response))]
internal partial class ProtocolJson : JsonSerializerContext;

public static class Wire
{
    public static byte[] Encode(Request request) => JsonSerializer.SerializeToUtf8Bytes(request, ProtocolJson.Default.Request);
    public static byte[] Encode(Response reply) => JsonSerializer.SerializeToUtf8Bytes(reply, ProtocolJson.Default.Response);
    public static Request? ReadRequest(ReadOnlySpan<byte> bytes) => JsonSerializer.Deserialize(bytes, ProtocolJson.Default.Request);
    public static Response ReadResponse(ReadOnlySpan<byte> bytes) => JsonSerializer.Deserialize(bytes, ProtocolJson.Default.Response)!;
}
