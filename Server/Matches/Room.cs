using System.Security.Cryptography;
using System.Text.Json;
using Encore.Rules;

namespace Encore.Server;

// Only the two socket readers and the clock can advance a room. No network I/O runs under this lock.
internal sealed class Room
{
    readonly Lock _turn = new();
    readonly ServerSettings _settings;
    readonly MatchEngine _engine;
    readonly Recording _recording;
    readonly Table _table;
    readonly Peer?[] _peers = new Peer?[2];
    readonly string[] _owners;
    readonly long[] _away = new long[2];
    readonly int[] _strikes = new int[2];
    readonly int[]?[] _chosen = new int[2][];
    readonly long _started;
    long? _finished;
    long _deadline;
    string _reason = "";
    int _revision;
    bool _retired;
    int _leavers;

    public string Id { get; } = RandomNumberGenerator.GetHexString(20, true);
    public string[] Tokens { get; } = [RandomNumberGenerator.GetHexString(48, true), RandomNumberGenerator.GetHexString(48, true)];
    public string Build => _recording.Signature;

    public Room(RuleBook book, ServerSettings settings, Peer left, Peer right, Band[] bands, long now)
    {
        _settings = settings;
        _started = now;
        _deadline = now + 1000L * settings.OpeningSeconds;
        _engine = new(book);
        _owners = [left.Owner!, right.Owner!];
        long seed = BitConverter.ToInt64(RandomNumberGenerator.GetBytes(8)) & 0x000fffffffffffff;
        _recording = new(book.Signature, seed, RandomNumberGenerator.GetInt32(2), bands, book.Rules.DefaultRival);
        _table = _recording.Begin(book);
        lock (_turn)
        {
            Bind(0, left);
            Bind(1, right);
            Publish(now);
        }
    }

    void Bind(int seat, Peer peer)
    {
        _peers[seat] = peer;
        _away[seat] = 0;
        peer.Room = this;
    }

    public bool Resume(Peer peer, string token, long now)
    {
        lock (_turn)
        {
            int seat = Array.IndexOf(Tokens, token);
            if (_retired || seat < 0 || _owners[seat] != peer.Owner || peer.Build != Build) return false;
            TickCore(now);
            if (_retired) return false;
            if (_peers[seat] is { } previous)
            {
                previous.Room = null;
                previous.Abort();
            }
            Bind(seat, peer);
            Sync(seat, now);
            if (_finished == null) Presence(1 - seat, now);
            return true;
        }
    }

    public void Disconnect(Peer peer, long now)
    {
        lock (_turn)
        {
            int seat = Array.IndexOf(_peers, peer);
            if (seat < 0) return;
            _peers[seat] = null;
            peer.Room = null;
            _away[seat] = now + _settings.ReconnectSeconds * 1000L;
            if (_finished == null) Presence(1 - seat, now);
        }
    }

    public string? LeaveResult(Peer peer)
    {
        lock (_turn)
        {
            int seat = Array.IndexOf(_peers, peer);
            if (_finished == null || seat < 0) return null;
            _peers[seat] = null;
            peer.Room = null;
            if (++_leavers == 2) _retired = true;
            return Tokens[seat];
        }
    }

    void Presence(int seat, long now) =>
        _peers[seat]?.Send(new { kind = "presence", room = Id, away_ms = Math.Max(0, _away[1 - seat] - now) });

    void Sync(int seat, long now, string move = "", IReadOnlyList<Frame>? events = null)
    {
        if (_peers[seat] is not { } peer) return;
        bool reveal = _reason == "score";
        peer.Send(new StageMessage(Id, _revision, Audience.ForSeat(_table, seat), Math.Max(0, _deadline - now),
            _chosen[seat] != null, _reason, Math.Max(0, _away[1 - seat] - now), move,
            events == null ? [] : Audience.Frames(events, seat), Tokens[seat],
            reveal ? _recording : null, reveal ? seat : null));
    }

    void Publish(long now, string move = "", IReadOnlyList<Frame>? events = null)
    {
        Sync(0, now, move, events);
        Sync(1, now, move, events);
    }

    public void Request(Peer peer, Request packet, long now)
    {
        lock (_turn)
        {
            int seat = Array.IndexOf(_peers, peer);
            if (seat < 0 || packet.Room != Id) return;
            TickCore(now);
            if (_retired) return;
            if (_finished != null) { Sync(seat, now); return; }
            if (packet.Kind == "resign") { End(1 - seat, "resign", now); return; }
            if (packet.Kind != "act" || packet.Rev != _revision)
            {
                Sync(seat, now);
                return;
            }
            if (_table.Opening)
            {
                Redraw(seat, packet.Move, now);
                return;
            }
            if (seat != _table.Side || MoveCodec.Parse(packet.Move) is not { } move || !Apply(move, now))
                Sync(seat, now);
            else _strikes[seat] = 0;
        }
    }

    void Redraw(int seat, JsonElement move, long now)
    {
        if (_chosen[seat] != null || move.ValueKind != JsonValueKind.Array || move.GetArrayLength() != 2
            || move[0].ValueKind != JsonValueKind.String || move[0].GetString() != "open"
            || MoveCodec.Redraw(move[1]) is not { } indexes || !Actions.ValidRedraw(_table, seat, indexes))
        {
            Sync(seat, now);
            return;
        }
        _chosen[seat] = indexes;
        if (_chosen[1 - seat] == null) Sync(seat, now);
        else Apply(new Move.Open(_chosen[0]!, _chosen[1]!), now);
    }

    bool Apply(Move move, long now)
    {
        var result = _engine.Submit(_table, move, animate: true);
        if (result == null) return false;
        _recording.Moves.Add(move);
        _revision++;
        if (_table.Winner >= 0)
        {
            _reason = "score";
            _finished = now;
        }
        else if (_revision >= _settings.MoveLimit)
        {
            End(-1, "expired", now);
            return true;
        }
        else if (move is Move.Pass or Move.Open) _deadline = now + _settings.TurnSeconds * 1000L;
        Publish(now, move.Kind, result.Frames);
        return true;
    }

    void End(int winner, string reason, long now)
    {
        _table.Winner = winner;
        _table.Offers.Clear();
        _finished = now;
        _reason = reason;
        _revision++;
        Publish(now);
    }

    public bool Tick(long now)
    {
        lock (_turn)
        {
            TickCore(now);
            return _retired;
        }
    }

    void TickCore(long now)
    {
        if (_retired) return;
        if (_finished != null)
        {
            if (now - _finished < _settings.ResultSeconds * 1000L) return;
            _retired = true;
            foreach (var peer in _peers)
                if (peer != null && peer.Room == this) peer.Room = null;
            return;
        }
        for (int s = 0; s < 2; s++)
        {
            if (_away[s] <= 0 || now < _away[s]) continue;
            End(1 - s, "left", now);
            return;
        }
        if (now - _started >= _settings.MatchSeconds * 1000L) { End(-1, "expired", now); return; }
        if (now < _deadline) return;
        if (_table.Opening)
        {
            Apply(new Move.Open(_chosen[0] ??= [], _chosen[1] ??= []), now);
            return;
        }
        if (++_strikes[_table.Side] >= _settings.Strikes) { End(1 - _table.Side, "timeout", now); return; }
        while (_table.Offers.Count > 0 && _finished == null)
            Apply(new Move.Pick(_table.Offers[0].Ids[0]), now);
        if (_finished == null) Apply(Move.EndTurn, now);
    }
}
