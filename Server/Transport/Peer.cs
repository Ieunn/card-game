using System.Text.Json;
using Encore.Rules;

namespace Encore.Server;

internal interface IIdentityVerifier
{
    ValueTask<string?> VerifyAsync(string provider, JsonElement proof, CancellationToken cancel);
}

internal sealed class GuestIdentity : IIdentityVerifier
{
    public ValueTask<string?> VerifyAsync(string provider, JsonElement proof, CancellationToken cancel) =>
        ValueTask.FromResult(provider == "guest" ? "" : (string?)null);
}

internal interface IOutbound
{
    bool TryWrite(byte[] message);
    void Abort();
}

internal sealed class Peer(IOutbound output)
{
    public string? Owner { get; set; }
    public string Build { get; set; } = "";
    public volatile Room? Room;
    public volatile bool Closing;

    public void Send<T>(T message)
    {
        var encoded = Wire.Encode(message);
        if (encoded.Length > Wire.OutputLimit && message is StageMessage stage)
            encoded = Wire.Encode(stage with { Frames = [], Move = "" });
        if (encoded.Length > Wire.OutputLimit || !output.TryWrite(encoded)) Abort();
    }

    public void Error(string code) => Send(new { kind = "error", code });

    public void Refuse(string code)
    {
        Error(code);
        Closing = true;
    }

    public void Abort()
    {
        Closing = true;
        output.Abort();
    }

    public void Ready(string reason = "") => Send(new { kind = "ready", reason });
}
