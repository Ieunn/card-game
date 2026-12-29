using Encore.Client;
using Encore.Shared;
using Godot;

namespace Encore.GodotHost;

internal sealed class WebSocketTransport(string folder) : ITransport
{
    readonly WebSocketPeer _peer = new();

    public TransportState Start(OnlineSettings settings)
    {
        if (!Uri.TryCreate(settings.Endpoint, UriKind.Absolute, out var uri)) return TransportState.Invalid;
        TlsOptions? tls = null;
        if (uri.Scheme == "wss")
        {
            X509Certificate? ca = null;
            if (settings.Trust is { Length: > 0 } name)
            {
                string file = Path.Combine(folder, name);
                if (!File.Exists(file)) return TransportState.Invalid;
                ca = new X509Certificate();
                if (ca.LoadFromString(File.ReadAllText(file)) != Error.Ok) return TransportState.Invalid;
            }
            tls = TlsOptions.Client(ca, settings.ServerName ?? "");
        }
        else if (uri.Scheme != "ws" || !uri.IsLoopback) return TransportState.Invalid;

        _peer.InboundBufferSize = settings.InboundBytes;
        _peer.MaxQueuedPackets = settings.QueuedPackets;
        return _peer.ConnectToUrl(settings.Endpoint, tls) == Error.Ok
            ? TransportState.Connecting : TransportState.Closed;
    }

    public TransportState Poll()
    {
        _peer.Poll();
        return _peer.GetReadyState() switch
        {
            WebSocketPeer.State.Open => TransportState.Open,
            WebSocketPeer.State.Connecting => TransportState.Connecting,
            _ => TransportState.Closed
        };
    }

    public Response? Receive() => _peer.GetAvailablePacketCount() > 0 ? Wire.ReadResponse(_peer.GetPacket()) : null;
    public bool Send(Request request) => _peer.Send(Wire.Encode(request), WebSocketPeer.WriteMode.Text) == Error.Ok;

    public void Dispose()
    {
        _peer.Close();
        _peer.Poll();
        _peer.Dispose();
    }
}
