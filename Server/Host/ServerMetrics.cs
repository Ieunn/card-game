using System.Diagnostics.Metrics;
using Encore.Matches;

namespace Encore.Server;

// One meter per host. No seat, user, deck or connection identifiers become metric labels.
internal sealed class ServerMetrics(Meter meter)
{
    public Histogram<long> TickDelay { get; } = meter.CreateHistogram<long>("clock.delay", "ms");
    public Histogram<double> TickTime { get; } = meter.CreateHistogram<double>("clock.tick", "ms");
    public Histogram<double> LoadTime { get; } = meter.CreateHistogram<double>("content.load", "ms");
    public Histogram<double> RequestTime { get; } = meter.CreateHistogram<double>("action.time", "ms");
    public Histogram<int> SentBytes { get; } = meter.CreateHistogram<int>("outbound.size", "By");
    public Counter<int> SlowPeers { get; } = meter.CreateCounter<int>("outbound.full");

    public void Observe(Lobby lobby)
    {
        meter.CreateObservableGauge("rooms.retained", () => lobby.Occupancy.Rooms);
        meter.CreateObservableGauge("queue.size", () => lobby.Occupancy.Waiting);
    }
}
