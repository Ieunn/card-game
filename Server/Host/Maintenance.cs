using System.Diagnostics;
using System.Runtime.InteropServices;
using Encore.Shared;
using Encore.Matches;

namespace Encore.Server;

internal sealed class Maintenance(Lobby lobby, ServerSettings settings, ContentSource source, ServerMetrics metrics)
    : BackgroundService
{
    readonly string? _runtime = Environment.GetEnvironmentVariable("RUNTIME_DIRECTORY");
    bool _draining;
    int _reload;
    DateTime _modified = source.Modified;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var signal = OperatingSystem.IsLinux() ? PosixSignalRegistration.Create(PosixSignal.SIGHUP, ctx =>
        {
            ctx.Cancel = true;
            Interlocked.Exchange(ref _reload, 1);
        }) : null;
        using var timer = new PeriodicTimer(TimeSpan.FromMilliseconds(settings.ReloadMs));
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            CheckUpgrade();
            Reload(Interlocked.Exchange(ref _reload, 0) != 0);
        }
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
            var changed = source.Modified;
            if (changed == _modified && !force) return;
            _modified = changed;
            var start = Stopwatch.GetTimestamp();
            var (release, content) = source.Load();
            metrics.LoadTime.Record(Stopwatch.GetElapsedTime(start).TotalMilliseconds);
            lobby.Replace(content);
            Console.WriteLine($"RELOADED release={release.Revision} rules={content.Signature}");
        }
        catch (Exception error) when (error is IOException or InvalidDataException or ArgumentException or
            UnauthorizedAccessException or System.Text.Json.JsonException)
        {
            Console.Error.WriteLine($"REJECTED content, retaining previous version: {error.Message}");
        }
    }
}
