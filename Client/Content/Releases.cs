using Encore.Shared;

namespace Encore.Client;

public sealed class Releases(string root)
{
    Release? _seen;
    double _elapsed;

    public ClientContent Open(string? reservation)
    {
        var release = reservation == null ? Release.Active(root) : new Release(reservation);
        _seen = release;
        return new(root, release);
    }

    // The shell calls this only between shows. No file receives a second, partial overlay.
    public ClientContent? Poll(ClientContent current, double elapsed)
    {
        _elapsed += elapsed;
        if (_elapsed < current.Tempo["reload_seconds"]) return null;
        _elapsed = 0;
        var release = Release.Active(root);
        if (_seen == release) return null;
        _seen = release;
        return release == current.Release ? null : new(root, release);
    }
}
