using System.Diagnostics;
using System.Net.WebSockets;
using System.Threading.Channels;
using System.Text.Json;
using Encore.Matches;
using Encore.Shared;

namespace Encore.Server;

internal sealed class Connection(WebSocket socket, ServerSettings settings, Lobby lobby, ServerMetrics metrics) : IOutbound
{
    // Exactly one sender per socket. A stalled client can reconnect for a full snapshot.
    readonly Channel<Response> _pending = Channel.CreateBounded<Response>(new BoundedChannelOptions(settings.SendQueue)
    {
        SingleReader = true,
        FullMode = BoundedChannelFullMode.Wait
    });
    double _budget = settings.PacketBurst;
    long _mark = Environment.TickCount64;

    public bool TryWrite(Response message)
    {
        if (_pending.Writer.TryWrite(message)) return true;
        metrics.SlowPeers.Add(1);
        return false;
    }

    public void Abort() => socket.Abort();

    public async Task Run(CancellationToken cancel)
    {
        var peer = new Peer(this);
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancel);
        var sending = SendLoop(cancel);
        try
        {
            var buffer = new byte[settings.PacketBytes];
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
                var start = Stopwatch.GetTimestamp();
                await lobby.Accept(peer, packet, now, timeout.Token);
                if (packet is ActionRequest)
                    metrics.RequestTime.Record(Stopwatch.GetElapsedTime(start).TotalMilliseconds);
                // Godot discards unread frames when a close arrives in the same poll as the refusal.
                if (peer.Closing && socket.State == WebSocketState.Open)
                {
                    timeout.CancelAfter(TimeSpan.FromSeconds(settings.CloseSeconds));
                    await socket.ReceiveAsync(buffer.AsMemory(), timeout.Token);
                }
            }
        }
        catch (Exception e) when (e is OperationCanceledException or WebSocketException or IOException or JsonException or NotSupportedException) { }
        finally
        {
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
            if (part.EndOfMessage) return Wire.ReadRequest(buffer.AsSpan(0, used));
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
                var bytes = Wire.Encode(message);
                await socket.SendAsync(bytes.AsMemory(), WebSocketMessageType.Text, true, timeout.Token);
                metrics.SentBytes.Record(bytes.Length);
                timeout.CancelAfter(Timeout.Infinite);
            }
            if (socket.State is WebSocketState.Open or WebSocketState.CloseReceived)
            {
                timeout.CancelAfter(TimeSpan.FromSeconds(settings.CloseSeconds));
                await socket.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, "", timeout.Token);
            }
        }
        catch (Exception e) when (e is OperationCanceledException or WebSocketException or IOException)
        {
            socket.Abort();
        }
    }
}
