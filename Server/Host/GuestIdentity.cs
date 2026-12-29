using Encore.Matches;

namespace Encore.Server;

internal sealed class GuestIdentity : IIdentityVerifier
{
    public ValueTask<string?> VerifyAsync(string provider, string proof, CancellationToken cancel) =>
        ValueTask.FromResult(provider == "guest" ? "" : (string?)null);
}
