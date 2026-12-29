using Encore.Shared;

namespace Encore.Client;

// All transitions run on the caller's pump. A transient disconnect keeps the seat,
// a terminal refusal releases it and lets the client pick up new content.
public sealed class Gateway : IDisposable
{
    readonly OnlineSettings _settings;
    readonly Func<ITransport> _connect;
    readonly Func<string>? _proof;
    readonly SeatCache _cache;
    readonly string _build;
    readonly string _release;
    ITransport? _socket;
    Enqueue? _wanted;
    string? _key;
    bool _sentHello;
    int _tries;
    long _now, _retryAt, _searchAt, _lastRx, _lastTx;

    public LinkState State { get; private set; }
    public string? Room { get; private set; }
    public int Revision { get; private set; } = -1;
    public bool Pending { get; private set; }
    public long AwayUntil { get; private set; }
    public long TurnEnd { get; private set; }
    public bool Stopped => State is LinkState.Version or LinkState.Identity or LinkState.Config;
    public bool Idle => Room == null && _key == null && _wanted == null && State != LinkState.Leaving;
    public event Action<StageMessage>? Stage;
    public event Action<string>? Problem;

    public Gateway(OnlineSettings settings, Func<ITransport> connect, SeatCache cache, string build,
        string release, string? key = null, Func<string>? proof = null)
    {
        _settings = settings;
        _connect = connect;
        _cache = cache;
        _build = build;
        _release = release;
        _key = key;
        _proof = proof;
        if (settings.Provider != "guest" && proof == null) Stop(LinkState.Config, "config");
    }

    void Remember(string? key)
    {
        if (_key == key) return;
        _key = key;
        _cache.Write(key, _release);
    }

    void ClearSeat()
    {
        Room = null;
        Revision = -1;
        Pending = false;
        AwayUntil = TurnEnd = 0;
        Remember(null);
    }

    void Stop(LinkState reason, string code)
    {
        _wanted = null;
        ClearSeat();
        CloseSocket();
        State = reason;
        Problem?.Invoke(code);
    }

    void Retry()
    {
        CloseSocket();
        var delays = _settings.RetrySeconds;
        _retryAt = _now + delays[Math.Min(_tries++, delays.Length - 1)] * 1000L;
        State = Room == null ? LinkState.Offline : LinkState.Returning;
    }

    bool Send(Request message)
    {
        if (_socket?.Send(message) != true) { Retry(); return false; }
        _lastTx = _now;
        return true;
    }

    public void Pump(long now)
    {
        if (Stopped) return;
        _now = now;
        if (State is LinkState.Offline or LinkState.Connecting && _wanted != null
            && now - _searchAt >= _settings.SearchSeconds * 1000L)
        {
            _wanted = null;
            Problem?.Invoke("offline");
        }
        if (_socket == null)
        {
            if (now < _retryAt) return;
            _socket = _connect();
            _lastRx = now;
            _sentHello = false;
            var start = _socket.Start(_settings);
            if (start == TransportState.Invalid) Stop(LinkState.Config, "config");
            else if (start == TransportState.Closed) Retry();
            else if (_tries == 0 && Room == null) State = LinkState.Connecting;
            return;
        }

        var status = _socket.Poll();
        if (status == TransportState.Open && !_sentHello)
        {
            _sentHello = Send(new Hello(_build, _settings.Provider, _proof?.Invoke() ?? "", _key));
            if (!_sentHello) return;
        }
        for (int i = 0; i < _settings.MaxPacketsPerPoll && _socket?.Receive() is { } packet; i++)
        {
            _lastRx = now;
            Handle(packet);
        }
        if (_socket == null) return;
        int wait = _settings.TimeoutSeconds + (_sentHello ? _settings.PulseSeconds : 0);
        if (status == TransportState.Closed || now - _lastRx > wait * 1000L) Retry();
        else if (status == TransportState.Open && now - _lastTx > _settings.PulseSeconds * 1000L) Send(new Pulse());
    }

    void Handle(Response message)
    {
        switch (message)
        {
            case Ready ready:
                bool lost = Room != null && _key != null;
                ClearSeat();
                _tries = 0;
                State = LinkState.Ready;
                if (lost || ready.Reason != "")
                {
                    _wanted = null;
                    Problem?.Invoke(lost ? "lost" : ready.Reason);
                }
                else if (_wanted != null) Enlist();
                break;
            case Waiting when _wanted != null:
                State = LinkState.Waiting;
                break;
            case StageMessage stage:
                if (stage.Room == Room && stage.Rev < Revision) break;
                _tries = 0;
                _wanted = null;
                Room = stage.Room;
                Revision = stage.Rev;
                Pending = false;
                TurnEnd = _now + stage.Clock;
                AwayUntil = _now + stage.AwayMs;
                State = stage.Cause == "" ? LinkState.Playing : LinkState.Finished;
                Remember(stage.Cause == "" ? stage.Key : null);
                Stage?.Invoke(stage);
                break;
            case Presence p when p.Room == Room:
                AwayUntil = _now + p.AwayMs;
                break;
            case Refusal { Code: "version" }:
                Stop(LinkState.Version, "version");
                break;
            case Refusal { Code: "identity" }:
                Stop(LinkState.Identity, "identity");
                break;
            case Refusal error:
                _wanted = null;
                if (Room == null) State = LinkState.Ready;
                Problem?.Invoke(error.Code);
                break;
        }
    }

    public void Queue(Band band)
    {
        if (Stopped || Room != null || _wanted != null) return;
        _searchAt = _now;
        _wanted = new(band, band.Style ?? []);
        if (State == LinkState.Ready) Enlist();
        else _retryAt = 0;
    }

    void Enlist()
    {
        State = LinkState.Joining;
        Send(_wanted!);
    }

    public void Cancel()
    {
        _wanted = null;
        if (State is not (LinkState.Joining or LinkState.Waiting)) return;
        State = LinkState.Leaving;
        Send(new Cancel());
    }

    public bool Act(ActionRequest action)
    {
        if (State != LinkState.Playing || Pending || action.Rev != Revision || action.Room != Room) return false;
        Pending = Send(action);
        return Pending;
    }

    public void Resign()
    {
        if (State == LinkState.Playing) Send(new Resign(Room!));
    }

    public void Leave()
    {
        if (State == LinkState.Returning) { ClearSeat(); Retry(); return; }
        if (State != LinkState.Finished) return;
        ClearSeat();
        State = LinkState.Leaving;
        Send(new Leave());
    }

    public void Dispose() => CloseSocket();

    void CloseSocket()
    {
        _socket?.Dispose();
        _socket = null;
    }
}
