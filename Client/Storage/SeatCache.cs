using System.Text.Json;
using Encore.Shared;

namespace Encore.Client;

public sealed record Reservation(string Endpoint, string Key, string Release, long Until);

public sealed class SeatCache(string? path, OnlineSettings settings)
{
    public Reservation? Read()
    {
        if (path == null || !File.Exists(path)) return null;
        var saved = JsonSerializer.Deserialize<Reservation>(File.ReadAllBytes(path), Data.Json);
        return saved?.Endpoint == settings.Endpoint && saved.Until > DateTimeOffset.UtcNow.ToUnixTimeSeconds()
            ? saved : null;
    }

    internal void Write(string? key, string release)
    {
        if (path == null) return;
        if (key == null) { File.Delete(path); return; }
        long until = DateTimeOffset.UtcNow.ToUnixTimeSeconds() + settings.SessionSeconds;
        var saved = new Reservation(settings.Endpoint, key, release, until);
        File.WriteAllBytes(path, Data.Encode(saved));
    }
}
