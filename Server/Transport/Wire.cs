using System.Text.Json;
using Encore.Rules;

namespace Encore.Server;

internal static class Wire
{
    public const int Protocol = 1;
    public const int InputLimit = 4096;
    public const int OutputLimit = 768 * 1024;
    public static byte[] Encode<T>(T message) => JsonSerializer.SerializeToUtf8Bytes(message, Data.Json);

    public static Request? Read(ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length is 0 or > InputLimit) return null;
        try { return JsonSerializer.Deserialize<Request>(bytes, Data.Json); }
        catch (JsonException) { return null; }
    }
}

internal sealed record Request
{
    public required string Kind { get; init; }
    public string? Room { get; init; }
    public int? Rev { get; init; }
    public JsonElement Move { get; init; }
    public JsonElement Band { get; init; }
    public int? Protocol { get; init; }
    public string? Build { get; init; }
    public string? Provider { get; init; }
    public JsonElement Auth { get; init; }
    public string? Resume { get; init; }
}

internal sealed record StageMessage(string Room, int Rev, Snapshot State, long Clock, bool Held, string Cause,
    long AwayMs, string Move, Frame[] Frames, string Key, Recording? Replay, int? Seat)
{
    public string Kind => "stage";
}
