using System.Diagnostics.Metrics;
using Encore.Shared;

namespace Encore.Matches;

public sealed class Lobby(MatchSettings settings, Catalog content, IIdentityVerifier identities, Meter meter)
{
    sealed record Ticket(Peer Peer, Enqueue Entry, long Entered);
    readonly Lock _gate = new();
    // A second compatible arrival immediately starts a room.
    Ticket? _waiting;
    readonly HashSet<Room> _rooms = [];
    readonly Dictionary<string, (Room Room, int Seat)> _sessions = [];
    readonly Counter<long> _results = meter.CreateCounter<long>("room.end");
    readonly Counter<long> _resumes = meter.CreateCounter<long>("seat.resume");
    readonly Histogram<long> _waitTime = meter.CreateHistogram<long>("queue.wait", "ms");
    Catalog _live = content;
    bool _draining;

    public (int Rooms, int Waiting) Occupancy
    {
        get { lock (_gate) return (_rooms.Count, _waiting == null ? 0 : 1); }
    }

    public bool Drain(bool requested)
    {
        lock (_gate)
        {
            _draining = requested;
            if (!requested) return false;
            _waiting?.Peer.Send(new Ready("busy"));
            _waiting = null;
            return _rooms.Count == 0;
        }
    }

    public void Replace(Catalog next)
    {
        lock (_gate)
        {
            if (_live.Signature != next.Signature)
            {
                _waiting?.Peer.Refuse("version");
                _waiting = null;
            }
            _live = next;
        }
    }

    public async ValueTask Accept(Peer peer, Request request, long now, CancellationToken cancel = default)
    {
        if (peer.Closing) return;
        if (peer.Owner == null)
        {
            if (request is Hello hello) await Admit(peer, hello, now, cancel);
            else peer.Refuse("identity");
            return;
        }
        if (request is Pulse) { peer.Send(new Pong()); return; }
        if (request is AtTable play && peer.Room is { } active)
        {
            active.Request(peer, play, now);
            return;
        }
        lock (_gate)
        {
            if (peer.Room is { } room)
            {
                if (request is Leave && room.LeaveResult(peer) is { } token)
                {
                    _sessions.Remove(token);
                    peer.Send(new Ready());
                }
                else room.Request(peer, new Sync(room.Id), now);
                return;
            }
            switch (request)
            {
                case Enqueue entry: Queue(peer, entry, now); break;
                case Cancel or Leave or Sync:
                    if (_waiting?.Peer == peer) _waiting = null;
                    peer.Send(new Ready());
                    break;
                default: peer.Send(new Refusal("request")); break;
            }
        }
    }

    async ValueTask Admit(Peer peer, Hello hello, long now, CancellationToken cancel)
    {
        var owner = await identities.VerifyAsync(hello.Provider, hello.Proof, cancel);
        if (owner == null) { peer.Refuse("identity"); return; }
        peer.Owner = owner;
        peer.Build = hello.Build;
        lock (_gate)
        {
            if (hello.Resume is { } key && _sessions.TryGetValue(key, out var seat))
            {
                if (peer.Build != seat.Room.Build) { peer.Refuse("version"); return; }
                if (seat.Room.Resume(peer, seat.Seat, now))
                {
                    _resumes.Add(1);
                    return;
                }
            }
            if (peer.Build != _live.Signature) peer.Refuse("version");
            else peer.Send(new Ready());
        }
    }

    // A name or preset label supplied by a player never identifies someone else's result.
    internal Band PublicBand(Enqueue entry)
    {
        var style = new Dictionary<string, string>();
        foreach (var (kind, id) in entry.Style)
            if (id != null && _live.Shop.Packs.TryGetValue(id, out var pack) && pack.Type == kind)
                style[kind] = id;
        var deck = entry.Deck;
        string? preset = _live.Presets.FirstOrDefault(p => p.Value.Matches(deck)).Key;
        return new(deck.Lead, deck.Cards) { Style = style, Preset = preset };
    }

    void Queue(Peer peer, Enqueue entry, long now)
    {
        if (_waiting?.Peer == peer) return;
        if (peer.Build != _live.Signature) { peer.Refuse("version"); return; }
        if (_draining || _rooms.Count >= settings.MaxRooms) { peer.Send(new Refusal("busy")); return; }
        if (!_live.Book.ValidDeck(entry.Deck)) { peer.Send(new Refusal("deck")); return; }
        if (_waiting is not { Peer.Closing: false } left)
        {
            _waiting = new(peer, entry, now);
            peer.Send(new Waiting());
            return;
        }
        _waiting = null;
        _waitTime.Record(now - left.Entered);
        var room = new Room(_live, settings, left.Peer, peer, [PublicBand(left.Entry), PublicBand(entry)], now, _results);
        _rooms.Add(room);
        for (int i = 0; i < room.Tokens.Length; i++) _sessions.Add(room.Tokens[i], (room, i));
    }

    public void Disconnect(Peer peer, long now)
    {
        lock (_gate)
        {
            if (_waiting?.Peer == peer) _waiting = null;
            peer.Room?.Disconnect(peer, now);
        }
    }

    public void Tick(long now)
    {
        Room[] rooms;
        lock (_gate)
        {
            if (_waiting is { } ticket && now - ticket.Entered >= settings.QueueSeconds * 1000L)
            {
                ticket.Peer.Send(new Ready("nobody"));
                _waiting = null;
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
