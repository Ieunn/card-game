using Encore.Client;
using Godot;

namespace Encore.GodotHost;

public partial class NetworkPort : RefCounted
{
    readonly Matchmaking _service;
    internal Gateway Link => _service.Gateway;
    public string State => Link.State.ToString().ToLowerInvariant();
    public bool Available => !Link.Stopped;
    public long AwayUntil => Link.AwayUntil;
    public long TurnEnd => Link.TurnEnd;
    public MatchPort? Match { get; private set; }

    [Signal] public delegate void ProblemEventHandler(string reason);

    internal NetworkPort(Matchmaking service)
    {
        _service = service;
        _service.Problem += reason => EmitSignal(SignalName.Problem, reason);
    }

    internal void Pump()
    {
        Link.Pump((long)Time.GetTicksMsec());
        if (Match == null && _service.Match is { } session) Match = new(session);
    }

    public void Queue() => _service.Queue();
    public void Cancel() => Link.Cancel();
    public void Resign() => Link.Resign();
    public void Leave()
    {
        _service.Leave();
        Match = null;
    }
}
