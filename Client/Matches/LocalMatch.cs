using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

public sealed class LocalMatch : IMatch
{
    readonly MatchEngine _game;
    readonly Audience _view;
    readonly Stack<Table> _undo = [];
    readonly Coach _coach;
    readonly Player _player;
    readonly string _autoplay;
    readonly Rehearsal? _lesson;
    Table _table;
    Turn? _turn;
    Task<Move>? _plan;

    public MatchMode Mode { get; }
    public Snapshot State { get; private set; }
    public Band[] Bands => Pair.Bands;
    public bool Human => Mode != MatchMode.Demo && _table.Winner < 0 && (_table.Opening || _table.Side == 0);
    public bool RequiresPlay => _lesson != null && _table.Turn == 0 && _table.Played == 0;
    public bool CanUndo => _undo.Count > 0 && _table.Winner < 0;
    public double Pause => _lesson?.Pause(_table) ?? 0;
    internal Pairing Pair { get; }
    internal bool AutoSave { get; }
    internal Checkpoint Checkpoint => new(Pair, _table);

    internal LocalMatch(ClientContent content, Player player, Pairing pair, MatchMode mode, bool autoSave, Table? saved = null)
    {
        _player = player;
        Pair = pair;
        Mode = mode;
        AutoSave = autoSave;
        _game = new(content.Catalog.Book);
        _view = new(_game, pair.Bands, 0, follow: mode == MatchMode.Demo);
        _coach = new(_game, content.Practice, Random.Shared);
        _autoplay = content.Practice.Autoplay;
        _table = saved ?? Deal.New(_game.Book, pair.Seed, pair.Bands, pair.First);
        if (mode == MatchMode.Lesson)
        {
            _lesson = new(content.Lesson);
            _lesson.Arrange(_table, _game.Book.Rules.Goal);
        }
        State = _view.View(_table);
    }

    public bool Keep(int[] indices) => Play(new Move.Open(indices, _coach.Mulligan(_table, 1)));
    public bool Play(Move action) => Human && _turn == null && !(action is Move.Pass && RequiresPlay) && Perform(action);

    bool Perform(Move move)
    {
        bool remember = Human && !_table.Opening && (move is not Move.Pass || !_undo.TryPeek(out var last)
            || last.Turn != _table.Turn);
        var before = remember ? _table.Copy() : null;
        if (!_game.Submit(_table, move, _view.Capture)) return false;
        if (before != null) _undo.Push(before);
        State = _view.View(_table);
        _turn = new(move.Kind, _view.TakeFrames());
        if (_table.Winner >= 0)
        {
            if (Mode == MatchMode.Play) _player.Record(State, false, AutoSave);
            else if (Mode == MatchMode.Lesson) _player.Graduate();
        }
        else if (AutoSave) _player.Remember(Checkpoint);
        return true;
    }

    public void BeginThinking()
    {
        if (Human || _table.Winner >= 0) return;
        if (_table.Opening)
            _plan = Task.FromResult<Move>(new Move.Open(_coach.Mulligan(_table, 0), _coach.Mulligan(_table, 1)));
        else if (_lesson?.Scripted(_table, _game.Actions) is { } script)
            _plan = Task.FromResult(script);
        else _plan = _coach.Plan(_table, _table.Side == 0 ? _autoplay : Pair.Level);
    }

    public Turn? TakeTurn()
    {
        if (_plan is { IsCompleted: true })
        {
            var action = _plan.GetAwaiter().GetResult();
            _plan = null;
            Perform(action);
        }
        var turn = _turn;
        _turn = null;
        return turn;
    }

    public void Undo()
    {
        _plan = null;
        _turn = null;
        _table = _undo.Pop();
        State = _view.View(_table);
        if (AutoSave) _player.Remember(Checkpoint);
    }
}
