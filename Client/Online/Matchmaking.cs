using Encore.Shared;

namespace Encore.Client;

public sealed class Matchmaking
{
    readonly Player _player;
    readonly int _limit;
    public Gateway Gateway { get; }
    public OnlineMatch? Match { get; private set; }
    public event Action<string>? Problem;

    public Matchmaking(Player player, Gateway gateway, int catchUpLimit)
    {
        _player = player;
        _limit = catchUpLimit;
        Gateway = gateway;
        Gateway.Stage += Receive;
        Gateway.Problem += OnProblem;
    }

    void Receive(StageMessage packet)
    {
        if (Match == null) Match = new(Gateway, _player, packet, _limit);
        else Match.Receive(packet);
    }

    void OnProblem(string reason)
    {
        if (reason is "lost" or "version" or "identity" or "config") Match?.Lost(reason);
        Problem?.Invoke(reason);
    }

    public void Queue() => Gateway.Queue(_player.Equipped());

    public void Leave()
    {
        Gateway.Leave();
        Match = null;
    }
}
