using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

public sealed class OnlineMatch : IMatch
{
    readonly Gateway _link;
    readonly Player _player;
    readonly Queue<StageMessage> _queue = [];
    readonly int _limit;
    StageMessage _current;
    bool _complete;

    public MatchMode Mode => MatchMode.Online;
    public Snapshot State => _current.State;
    public Band[]? Bands => _current.Bands;
    public bool Held => _current.Held;
    public string Cause => _current.Cause;
    public int Backlog => _queue.Count;
    public bool Interrupt => _queue.TryPeek(out var packet) && packet.Move == "";
    public bool Human => _link.State == LinkState.Playing && !_link.Pending && _link.Revision == _current.Rev
        && (State.Board.Opening ? !Held : State.Board.Side == 0);

    internal OnlineMatch(Gateway link, Player player, StageMessage first, int limit)
    {
        _link = link;
        _player = player;
        _current = first;
        _limit = limit;
        Accept(first);
    }

    // Persist a confirmed result as soon as it arrives, even if playback is still catching up.
    void Accept(StageMessage packet)
    {
        _complete = packet.Cause != "";
        if (packet.State.Winner >= 0) _player.Record(packet.State, true);
    }

    internal void Receive(StageMessage packet)
    {
        if (_complete) return;
        Accept(packet);
        if (packet.Move == "" || _queue.Count >= _limit)
        {
            _queue.Clear();
            packet = packet with { Frames = [], Move = "" };
        }
        _queue.Enqueue(packet);
    }

    internal void Lost(string reason) => Receive(_current with { Cause = reason, Move = "" });

    public Turn? TakeTurn()
    {
        if (!_queue.TryDequeue(out var packet)) return null;
        _current = packet;
        return new(packet.Move, packet.Frames);
    }

    public bool Keep(int[] indices) => Human && _link.Act(new Redraw(_current.Room, _current.Rev, indices));

    public bool Play(Move action)
    {
        if (!Human) return false;
        string room = _current.Room;
        int rev = _current.Rev;
        return action switch
        {
            Move.Play p => _link.Act(new Play(room, rev, p.Uid, p.Target, p.Slot)),
            Move.Pick p => _link.Act(new Pick(room, rev, p.Id)),
            Move.Pass => _link.Act(new Pass(room, rev)),
            _ => false
        };
    }
}
