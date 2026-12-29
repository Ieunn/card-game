using Encore.Shared;

namespace Encore.Matches;

public interface IIdentityVerifier
{
    ValueTask<string?> VerifyAsync(string provider, string proof, CancellationToken cancel);
}

public interface IOutbound
{
    bool TryWrite(Response message);
    void Abort();
}

public sealed class Peer(IOutbound output)
{
    public string? Owner { get; internal set; }
    internal string Build { get; set; } = "";
    internal volatile Room? Room;
    public bool Closing => _closing;
    volatile bool _closing;

    internal void Send(Response message)
    {
        if (!output.TryWrite(message)) Abort();
    }

    internal void Refuse(string code)
    {
        Send(new Refusal(code));
        _closing = true;
    }

    internal void Abort()
    {
        _closing = true;
        output.Abort();
    }
}
