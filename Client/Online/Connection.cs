using Encore.Shared;

namespace Encore.Client;

public sealed record OnlineSettings(string Provider, string Endpoint, int TimeoutSeconds, int PulseSeconds,
    int[] RetrySeconds, int MaxPacketsPerPoll, int SessionSeconds, int SearchSeconds, int InboundBytes,
    int QueuedPackets, string? Trust = null, string? ServerName = null);

public enum TransportState { Connecting, Open, Closed, Invalid }
public interface ITransport : IDisposable
{
    TransportState Start(OnlineSettings settings);
    TransportState Poll();
    Response? Receive();
    bool Send(Request request);
}

public enum LinkState
{
    Offline, Connecting, Ready, Joining, Waiting, Playing, Returning, Finished, Leaving, Version, Identity, Config
}
