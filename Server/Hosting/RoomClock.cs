using System.Runtime.InteropServices;
using Encore.Rules;

namespace Encore.Server;

internal sealed class RoomClock(Lobby lobby, ServerSettings settings, ContentSource source, string root)
{
    readonly string? _runtime = Environment.GetEnvironmentVariable("RUNTIME_DIRECTORY");
    bool _draining;
    int _reload;
    DateTime _modified = File.GetLastWriteTimeUtc(Path.Combine(root, Release.Marker));

    public async Task Run(CancellationToken cancel)
    {
        using var signal = OperatingSystem.IsLinux() ? PosixSignalRegistration.Create(PosixSignal.SIGHUP, ctx =>
        {
            ctx.Cancel = true;
            Interlocked.Exchange(ref _reload, 1);
        }) : null;
        using var timer = new PeriodicTimer(TimeSpan.FromMilliseconds(settings.TickMs));
        var pollAt = Environment.TickCount64;
        try
        {
            while (await timer.WaitForNextTickAsync(cancel))
            {
                var now = Environment.TickCount64;
                lobby.Tick(now);
                bool force = Interlocked.Exchange(ref _reload, 0) != 0;
                if (now < pollAt && !force) continue;
                pollAt = now + 1000;
                CheckUpgrade();
                Reload(force);
            }
        }
        catch (OperationCanceledException) when (cancel.IsCancellationRequested) { }
    }

    // systemd owns this directory for the lifetime of one process.
    void CheckUpgrade()
    {
        if (string.IsNullOrEmpty(_runtime)) return;
        bool requested = Directory.Exists(Path.Combine(_runtime, "drain"));
        if (!requested && !_draining) return;
        _draining = requested;
        if (!lobby.Drain(requested)) return;
        string ready = Path.Combine(_runtime, "drained");
        if (File.Exists(ready)) return;
        try { File.WriteAllText(ready, "ready"); }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Console.Error.WriteLine($"Cannot acknowledge upgrade: {e.Message}");
        }
    }

    void Reload(bool force)
    {
        try
        {
            var changed = File.GetLastWriteTimeUtc(Path.Combine(root, Release.Marker));
            if (changed == _modified && !force) return;
            _modified = changed;
            var (release, content) = source.Load();
            lobby.Replace(content);
            Console.WriteLine($"RELOADED release={release.Revision} rules={content.Book.Signature}");
        }
        catch (Exception error) when (error is IOException or InvalidDataException or
            UnauthorizedAccessException or System.Text.Json.JsonException)
        {
            Console.Error.WriteLine($"REJECTED content, retaining previous version: {error.Message}");
        }
    }
}
