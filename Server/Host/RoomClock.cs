using System.Diagnostics;
using Encore.Matches;

namespace Encore.Server;

internal sealed class RoomClock(Lobby lobby, ServerSettings settings, ServerMetrics metrics) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromMilliseconds(settings.TickMs));
        long last = Environment.TickCount64;
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            long now = Environment.TickCount64;
            metrics.TickDelay.Record(Math.Max(0, now - last - settings.TickMs));
            last = now;
            var start = Stopwatch.GetTimestamp();
            lobby.Tick(now);
            metrics.TickTime.Record(Stopwatch.GetElapsedTime(start).TotalMilliseconds);
        }
    }
}
