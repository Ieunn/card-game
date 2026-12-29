using System.Diagnostics.Metrics;
using System.Security.Cryptography;
using Encore.Shared;
using Encore.Rules;

namespace Encore.Matches;

// Only the two socket readers and the clock can advance a room. No network I/O runs under this lock.
internal sealed class Room
{
    readonly Lock _turn = new();
    readonly MatchSettings _settings;
    readonly Counter<long> _results;
    readonly MatchEngine _engine;
    readonly Band[] _bands;
    readonly Table _table;
    readonly Audience[] _views;
    readonly Observe _observe;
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
    public string Build { get; }

    public Room(Catalog catalog, MatchSettings settings, Peer left, Peer right, Band[] bands, long now,
        Counter<long> results)
    {
        _settings = settings;
        _results = results;
        _started = now;
        _deadline = now + 1000L * settings.OpeningSeconds;
        Build = catalog.Signature;
        _engine = new(catalog.Book);
        _views = [new(_engine, bands, 0), new(_engine, bands, 1)];
        _observe = _views[0].Capture;
        _observe += _views[1].Capture;
        _owners = [left.Owner!, right.Owner!];
        _bands = bands;
        _table = Deal.New(catalog.Book, Random.Shared.Next(), bands, Random.Shared.Next(2));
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

    public bool Resume(Peer peer, int seat, long now)
    {
        lock (_turn)
        {
            if (_owners[seat] != peer.Owner) return false;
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
        _peers[seat]?.Send(new Presence(Id, Math.Max(0, _away[1 - seat] - now)));

    void Sync(int seat, long now, string move = "")
    {
        var events = _views[seat].TakeFrames();
        if (_peers[seat] is not { } peer) return;
        Band[]? result = _reason == "score" ? [_bands[seat], _bands[1 - seat]] : null;
        peer.Send(new StageMessage(Id, _revision, _views[seat].View(_table), Math.Max(0, _deadline - now),
            _chosen[seat] != null, _reason, Math.Max(0, _away[1 - seat] - now), move,
            move == "" ? [] : events, Tokens[seat], result));
    }

    void Publish(long now, string move = "")
    {
        if (_finished != null) _results.Add(1, new KeyValuePair<string, object?>("cause", _reason));
        Sync(0, now, move);
        Sync(1, now, move);
    }

    public void Request(Peer peer, AtTable request, long now)
    {
        lock (_turn)
        {
            int seat = Array.IndexOf(_peers, peer);
            if (seat < 0 || request.Room != Id) return;
            TickCore(now);
            if (_retired) return;
            if (_finished != null) { Sync(seat, now); return; }
            if (request is Resign) { End(1 - seat, "resign", now); return; }
            if (request is not ActionRequest action || action.Rev != _revision)
            {
                Sync(seat, now);
                return;
            }
            if (_table.Opening)
            {
                if (action is Redraw redraw && _chosen[seat] == null && Actions.ValidRedraw(_table, seat, redraw.Indices))
                    _chosen[seat] = redraw.Indices;
                if (_chosen[0] is { } left && _chosen[1] is { } right) Apply(new Move.Open(left, right), now);
                else Sync(seat, now);
                return;
            }
            Move? move = action switch
            {
                Play play => new Move.Play(play.Uid, play.Target, play.Slot),
                Pick pick => new Move.Pick(pick.Id),
                Pass => Move.EndTurn,
                _ => null
            };
            if (seat != _table.Side || move == null || !Apply(move, now)) Sync(seat, now);
            else _strikes[seat] = 0;
        }
    }

    bool Apply(Move move, long now)
    {
        if (!_engine.Submit(_table, move, _observe)) return false;
        if (_table.Winner >= 0)
        {
            _reason = "score";
            _finished = now;
        }
        else if (_revision + 1 >= _settings.MoveLimit)
        {
            End(-1, "expired", now);
            return true;
        }
        else if (move is Move.Pass or Move.Open) _deadline = now + _settings.TurnSeconds * 1000L;
        _revision++;
        Publish(now, move.Kind);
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
