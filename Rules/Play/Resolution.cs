namespace Encore.Rules;

// Nested effects of one move share one budget and one random stream.
public sealed class Resolution
{
    public Table T { get; }
    public RuleBook Book { get; }
    public Actions Actions { get; }
    public Hands Hands => _hands ??= new(this);
    public Performance Band => _band ??= new(this);
    public Records Records => _records ??= new(this);
    public Random Dice => _dice ??= new Random(_seed);
    Hands? _hands;
    Performance? _band;
    Records? _records;
    Random? _dice;
    readonly int _seed;
    public bool Observed => _observe != null;
    public int Steps { get; private set; }
    public bool Exhausted => Steps >= Book.Rules.EffectsLimit;

    readonly bool _behind;
    readonly Observe? _observe;

    internal Resolution(MatchEngine engine, Table t, Observe? observe, int seed)
    {
        T = t;
        Book = engine.Book;
        Actions = engine.Actions;
        _seed = seed;
        _observe = observe;
        _behind = t.Hearts[t.Side] < t.Hearts[1 - t.Side];
    }

    public void Emit(string kind, Piece? card = null, int? n = null, int? target = null, int? paid = null,
        bool? steal = null, bool? hit = null, bool? hold = null, bool? lucky = null, int[]? targets = null) =>
        _observe?.Invoke(T, new(kind, card, n, target, paid, steal, hit, hold, lucky, targets));

    public void Score(int value, Piece card, bool steal = false)
    {
        int a = T.Side;
        if (steal)
        {
            value = Math.Min(T.Hearts[1 - a], value);
            T.Hearts[1 - a] -= value;
        }
        if (value <= 0) return;
        T.Hearts[a] += value;
        Emit("score", card, value, steal: steal);
    }

    public void Notify(Trigger trigger, Piece? source = null)
    {
        // Reactions may remove other listeners or add new ones. Only the original row reacts.
        var row = trigger is Trigger.Held or Trigger.WaitExit ? T.Hands[T.Side] : T.Stage;
        List<Piece>? listeners = null;
        foreach (var member in row)
            if (member != source && Book[member.Id].Responds(trigger)) (listeners ??= []).Add(member);
        if (listeners == null) return;
        foreach (var member in listeners)
            if (row.Contains(member)) Fire(member, trigger);
    }

    bool Fits(Condition when) => when switch
    {
        Condition.Solo => T.Stage.Count == 1,
        Condition.Pair => T.Stage.Count == 2,
        Condition.Full => T.Stage.Count == Book.Rules.StageSize,
        Condition.First => T.Played == 1,
        Condition.Third => T.Played == 3,
        Condition.Behind => _behind,
        Condition.Empty => T.Beats == 0,
        _ => true
    };

    int Count(Effect f) => f.Per switch
    {
        Scale.Stage => T.Stage.Count,
        Scale.Played => Math.Max(0, T.Played - 1),
        Scale.Others => Math.Max(0, T.Stage.Count - 1),
        Scale.Hand => T.Hands[T.Side].Count,
        Scale.Musicians => T.Hands[T.Side].Count(c => Book[c.Id].Musician),
        Scale.Big => T.Hands[T.Side].Count(c => Book[c.Id].Cost >= f.MinCost),
        _ => 1
    };

    public void Fire(Piece card, Trigger trigger, int target = 0)
    {
        foreach (var (fx, run) in Book.Script(card.Id))
        {
            if (Exhausted) break;
            if (fx.On != trigger || !Fits(fx.When)) continue;
            Steps++;
            if (fx.Flip == null) run(this, card, fx, fx.N * Count(fx), target);
            else for (int i = 0; i < fx.Flip; i++)
                if (Flip(card)) run(this, card, fx, fx.N * Count(fx), target);
        }
    }

    bool Flip(Piece card)
    {
        bool heads = Dice.Next(2) == 1;
        Piece? saved = null;
        if (!heads)
        {
            foreach (var c in T.Stage)
            {
                int limit = Book[c.Id].Lucky;
                if (limit == 0 || T.Lucky.Count(uid => uid == c.Uid) >= limit) continue;
                saved = c;
                T.Lucky.Add(c.Uid);
                break;
            }
        }
        Emit("coin", card, hit: heads, hold: saved != null);
        if (saved != null) Emit("coin", saved, hit: true, lucky: true);
        Notify(Trigger.Coin, card);
        return heads || saved != null;
    }
}
