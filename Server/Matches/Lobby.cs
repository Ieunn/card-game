using System.Text.Json;
using Encore.Rules;

namespace Encore.Server;

internal sealed class Lobby(ServerSettings settings, Content content, IIdentityVerifier identities)
{
    sealed record Ticket(Peer Peer, Band Band, long Entered);
    readonly Lock _gate = new();
    readonly List<Ticket> _queue = [];
    readonly HashSet<Room> _rooms = [];
    readonly Dictionary<string, Room> _sessions = [];
    Content _live = content;
    bool _draining;

    public bool Drain(bool requested)
    {
        lock (_gate)
        {
            _draining = requested;
            if (!requested) return false;
            foreach (var ticket in _queue) ticket.Peer.Ready("busy");
            _queue.Clear();
            return _rooms.Count == 0;
        }
    }

    public void Replace(Content next)
    {
        lock (_gate)
        {
            if (_live.Book.Signature != next.Book.Signature)
            {
                foreach (var ticket in _queue) ticket.Peer.Refuse("version");
                _queue.Clear();
            }
            _live = next;
        }
    }

    public async ValueTask Accept(Peer peer, Request request, long now, CancellationToken cancel = default)
    {
        if (peer.Closing) return;
        if (peer.Owner == null)
        {
            await Admit(peer, request, now, cancel);
            return;
        }
        if (request.Kind == "pulse") { peer.Send(new { kind = "pong" }); return; }
        if (peer.Room is { } active && request.Kind != "leave")
        {
            active.Request(peer, request, now);
            return;
        }
        lock (_gate)
        {
            if (peer.Room is { } room)
            {
                if (request.Kind == "leave" && room.LeaveResult(peer) is { } token)
                {
                    _sessions.Remove(token);
                    peer.Ready();
                }
                else room.Request(peer, request, now);
                return;
            }
            switch (request.Kind)
            {
                case "queue": Enqueue(peer, request.Band, now); break;
                case "cancel":
                case "leave":
                case "sync":
                    _queue.RemoveAll(t => t.Peer == peer);
                    peer.Ready();
                    break;
                default: peer.Error("request"); break;
            }
        }
    }

    async ValueTask Admit(Peer peer, Request request, long now, CancellationToken cancel)
    {
        if (request.Kind != "hello" || request.Protocol != Wire.Protocol || request.Build == null)
        {
            peer.Refuse("version");
            return;
        }
        if (request.Provider == null || request.Auth.ValueKind is not (JsonValueKind.Object or JsonValueKind.Undefined)
            || await identities.VerifyAsync(request.Provider, request.Auth, cancel) is not { } owner)
        {
            peer.Refuse("identity");
            return;
        }
        peer.Owner = owner;
        peer.Build = request.Build;
        lock (_gate)
        {
            // Authenticate first and validate against the pinned room before consulting the current release.
            if (request.Resume is { Length: > 0 } key && _sessions.TryGetValue(key, out var room))
            {
                if (peer.Build != room.Build) { peer.Refuse("version"); return; }
                if (room.Resume(peer, key, now)) return;
            }
            if (peer.Build != _live.Book.Signature) peer.Refuse("version");
            else peer.Ready();
        }
    }

    void Enqueue(Peer peer, JsonElement element, long now)
    {
        if (_queue.Any(t => t.Peer == peer)) return;
        if (peer.Build != _live.Book.Signature) { peer.Refuse("version"); return; }
        if (_draining || _rooms.Count >= settings.MaxRooms) { peer.Error("busy"); return; }
        Band? band = null;
        if (element.ValueKind == JsonValueKind.Object)
        {
            try
            {
                if (element.Deserialize<Band>(Data.Json) is { } supplied) band = _live.PublicBand(supplied);
            }
            catch (JsonException) { }
        }
        if (band == null) { peer.Error("deck"); return; }
        _queue.RemoveAll(t => t.Peer.Closing);
        if (_queue.Count == 0)
        {
            _queue.Add(new(peer, band, now));
            peer.Send(new { kind = "waiting" });
            return;
        }
        var left = _queue[0];
        _queue.RemoveAt(0);
        var room = new Room(_live.Book, settings, left.Peer, peer, [left.Band, band], now);
        _rooms.Add(room);
        foreach (string token in room.Tokens) _sessions.Add(token, room);
    }

    public void Disconnect(Peer peer, long now)
    {
        lock (_gate)
        {
            _queue.RemoveAll(t => t.Peer == peer);
            peer.Room?.Disconnect(peer, now);
        }
    }

    public void Tick(long now)
    {
        Room[] rooms;
        lock (_gate)
        {
            for (int i = _queue.Count - 1; i >= 0; i--)
            {
                if (now - _queue[i].Entered < settings.QueueSeconds * 1000L) continue;
                _queue[i].Peer.Ready("nobody");
                _queue.RemoveAt(i);
            }
            rooms = [.. _rooms];
        }
        foreach (var room in rooms)
        {
            if (!room.Tick(now)) continue;
            lock (_gate)
            {
                _rooms.Remove(room);
                foreach (var token in room.Tokens) _sessions.Remove(token);
            }
        }
    }
}
