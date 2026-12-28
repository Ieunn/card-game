namespace Encore.Rules;

// All nested effects of one move share one budget, one random stream and one timeline.
internal sealed class Resolution
{
    public Table T { get; }
    public RuleBook Book { get; }
    public Actions Actions { get; }
    public Hands Hands { get; }
    public Performance Band { get; }
    public Records Records { get; }
    public List<Frame> Frames { get; } = [];
    public RandomStream Dice;
    public int Steps { get; private set; }
    public bool Random { get; set; }
    public bool Exhausted => Steps >= Book.Rules.EffectsLimit;

    readonly bool _behind;
    readonly bool _animate;
    readonly Effects _effects;

    public Resolution(MatchEngine engine, Table t, bool animate)
    {
        T = t;
        Book = engine.Book;
        Actions = engine.Actions;
        Dice.State = t.Rng;
        _animate = animate;
        _behind = t.Hearts[t.Side] < t.Hearts[1 - t.Side];
        _effects = new(this);
        Hands = new(this);
        Band = new(this);
        Records = new(this);
    }

    public void Emit(string kind, Piece? card = null, int? n = null, int? target = null, int? paid = null,
        bool? steal = null, bool? baseScore = null, bool? hit = null, bool? hold = null, bool? lucky = null,
        string? pool = null, int[]? targets = null)
    {
        if (!_animate) return;
        object source = card switch
        {
            null => new { },
            { Uid: 0 } => new { card.Id, card.Uid },
            _ => card with { }
        };
        Frames.Add(new(kind, T.Side, source, Snapshot.Capture(T))
        {
            N = n,
            Target = target,
            Paid = paid,
            Steal = steal,
            BaseScore = baseScore,
            Hit = hit,
            Hold = hold,
            Lucky = lucky,
            Pool = pool,
            Targets = targets
        });
    }

    public void Score(int value, Piece card, bool steal = false, bool baseScore = false)
    {
        int a = T.Side;
        if (steal)
        {
            value = Math.Min(T.Hearts[1 - a], value);
            T.Hearts[1 - a] -= value;
        }
        if (value <= 0) return;
        T.Hearts[a] += value;
        T.Peak[a] = Math.Max(T.Peak[a], T.Hearts[a] - T.Base[a]);
        Emit("score", card, value, steal: steal, baseScore: baseScore);
    }

    public void Notify(string trigger, Piece source)
    {
        foreach (var c in T.Stage.ToArray())
            if (c.Uid != source.Uid && T.Stage.Contains(c)) Fire(c, trigger);
    }

    bool Fits(string when) => when switch
    {
        "solo" => T.Stage.Count == 1,
        "pair" => T.Stage.Count == 2,
        "full" => T.Stage.Count == Book.Rules.StageSize,
        "first" => T.Played == 1,
        "third" => T.Played == 3,
        "behind" => _behind,
        "empty" => T.Beats == 0,
        _ => true
    };

    public void Fire(Piece card, string trigger, int target = 0)
    {
        foreach (var fx in Book[card.Id].Effects)
        {
            if (Exhausted) break;
            if (fx.On != trigger || !Fits(fx.When)) continue;
            Steps++;
            if (fx.Flip == null) _effects.Apply(card, fx, target);
            else for (int i = 0; i < fx.Flip; i++)
                if (Flip(card)) _effects.Apply(card, fx, target);
        }
    }

    bool Flip(Piece card)
    {
        Random = true;
        bool heads = (Dice.Next() & 1) != 0;
        Piece? saved = null;
        if (!heads)
        {
            foreach (var c in T.Stage)
            {
                var fx = Book[c.Id].Effects.FirstOrDefault(e => e.On == "tails");
                if (fx == null || T.Lucky.Count(uid => uid == c.Uid) >= fx.N) continue;
                saved = c;
                T.Lucky.Add(c.Uid);
                break;
            }
        }
        Emit("coin", card, hit: heads, hold: saved != null);
        if (saved != null) Emit("coin", saved, hit: true, lucky: true);
        Notify("coin", card);
        return heads || saved != null;
    }
}
