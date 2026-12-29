using Encore.Client;
using Encore.Rules;
using Godot;
using Map = Godot.Collections.Dictionary;
using GArray = Godot.Collections.Array;

namespace Encore.GodotHost;

public partial class MatchPort : RefCounted
{
    internal IMatch Session { get; }
    readonly BoardView _view;
    public Map Position { get; private set; }
    public string Mode { get; }
    public bool Human => Session.Human;
    public bool CanPass => Session is not LocalMatch { RequiresPlay: true };
    public bool CanUndo => Session is LocalMatch { CanUndo: true };
    public double Pause => Session is LocalMatch local ? local.Pause : 0;
    public bool Held => Session is OnlineMatch { Held: true };
    public bool Interrupt => Session is OnlineMatch { Interrupt: true };
    public string Cause => Session is OnlineMatch remote ? remote.Cause : "";
    public int Backlog => Session is OnlineMatch remote ? remote.Backlog : 0;
    public bool HasBands => Session.Bands != null;

    internal MatchPort(IMatch session)
    {
        Session = session;
        Mode = session.Mode.ToString().ToLowerInvariant();
        _view = new(session.State);
        Position = _view.Position(session.State);
    }

    public GArray Bands() => ViewData.Bands(Session.Bands!);
    public bool Keep(GArray selected) => Session.Keep(selected.Select(n => n.AsInt32()).Order().ToArray());
    public bool Play(int uid, int target, int slot) => Session.Play(new Move.Play(uid, target, slot < 0 ? null : slot));
    public bool Pick(string id) => Session.Play(new Move.Pick(id));
    public bool Pass() => Session.Play(Move.EndTurn);
    public void Think() => ((LocalMatch)Session).BeginThinking();

    public Map? TakeTurn()
    {
        if (Session.TakeTurn() is not { } turn) return null;
        Position = _view.Position(Session.State);
        return new() { ["move"] = turn.Move, ["frames"] = _view.Events(turn.Frames) };
    }

    public void Undo()
    {
        ((LocalMatch)Session).Undo();
        Position = _view.Position(Session.State);
    }
}
