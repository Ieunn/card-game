using System.Net.WebSockets;
using System.Threading.Channels;

namespace Encore.Server;

internal sealed class Connection(WebSocket socket, ServerSettings settings, Lobby lobby) : IOutbound
{
    // Exactly one sender per socket. A stalled client can reconnect for a full snapshot.
    readonly Channel<byte[]> _pending = Channel.CreateBounded<byte[]>(new BoundedChannelOptions(settings.SendQueue)
    {
        SingleReader = true,
        FullMode = BoundedChannelFullMode.Wait
    });
    double _budget = settings.PacketBurst;
    long _mark = Environment.TickCount64;

    public bool TryWrite(byte[] message) => _pending.Writer.TryWrite(message);
    public void Abort() => socket.Abort();

    public async Task Run(CancellationToken cancel)
    {
        var peer = new Peer(this);
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        var sending = SendLoop(cancel);
        try
        {
            var buffer = new byte[Wire.InputLimit + 1];
            while (!peer.Closing && socket.State == WebSocketState.Open && !cancel.IsCancellationRequested)
            {
                timeout.CancelAfter(TimeSpan.FromSeconds(peer.Owner == null ? settings.HelloSeconds : settings.SilenceSeconds));
                var packet = await ReadMessage(buffer, timeout.Token);
                if (packet == null) break;
                long now = Environment.TickCount64;
                _budget = Math.Min(settings.PacketBurst, _budget + (now - _mark) * settings.PacketsPerSecond / 1000.0);
                _mark = now;
                if (_budget < 1) break;
                _budget--;
                await lobby.Accept(peer, packet, now, timeout.Token);
                // Godot discards unread frames when a close arrives in the same poll as the refusal.
                if (peer.Closing && socket.State == WebSocketState.Open)
                {
                    timeout.CancelAfter(TimeSpan.FromSeconds(2));
                    await socket.ReceiveAsync(buffer.AsMemory(), timeout.Token);
                }
            }
        }
        catch (Exception e) when (e is OperationCanceledException or WebSocketException or IOException) { }
        finally
        {
            peer.Closing = true;
            lobby.Disconnect(peer, Environment.TickCount64);
            _pending.Writer.TryComplete();
            await sending;
        }
    }

    async Task<Request?> ReadMessage(byte[] buffer, CancellationToken cancel)
    {
        int used = 0;
        while (used < buffer.Length)
        {
            var part = await socket.ReceiveAsync(buffer.AsMemory(used), cancel);
            if (part.MessageType != WebSocketMessageType.Text) return null;
            used += part.Count;
            if (part.EndOfMessage) return Wire.Read(buffer.AsSpan(0, used));
        }
        return null;
    }

    async Task SendLoop(CancellationToken cancel)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        try
        {
            await foreach (var message in _pending.Reader.ReadAllAsync(cancel))
            {
                if (socket.State != WebSocketState.Open) break;
                timeout.CancelAfter(TimeSpan.FromSeconds(settings.SilenceSeconds));
                await socket.SendAsync(message.AsMemory(), WebSocketMessageType.Text, true, timeout.Token);
                timeout.CancelAfter(Timeout.Infinite);
            }
            if (socket.State is WebSocketState.Open or WebSocketState.CloseReceived)
            {
                timeout.CancelAfter(TimeSpan.FromSeconds(2));
                await socket.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, "", timeout.Token);
            }
        }
        catch (Exception e) when (e is OperationCanceledException or WebSocketException or IOException)
        {
            socket.Abort();
        }
    }
}
