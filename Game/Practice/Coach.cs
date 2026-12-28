using Encore.Rules;
using Godot;
using Map = Godot.Collections.Dictionary;

namespace Encore.Client;

// Only the local practice opponent uses this search. It submits ordinary moves to the same engine.
internal sealed class Coach(MatchEngine engine)
{
    RuleBook Book => engine.Book;
    Actions Actions => engine.Actions;
    Rival _spec = null!;
    RandomNumberGenerator _noise = null!;
    int _side;
    string _mode = "";
    public int Calls { get; private set; }

    public List<int> Mulligan(Table t, int side)
    {
        var keep = new HashSet<string>();
        List<int> redraw = [];
        var hand = t.Hands[side];
        for (int i = 0; i < hand.Count; i++)
        {
            var id = hand[i].Id;
            var d = Book[id];
            bool duplicate = !keep.Add(id);
            if (d.Cost > Book.Rules.StartBeats[0] + 1 && !d.Does("cut")
                || duplicate && d.Cost > 1 || d.Target is "history" or "opposing" or "played") redraw.Add(i);
        }
        return redraw;
    }

    public Move? Choose(Table t, string level, long seed, Map variations, string mode)
    {
        _side = t.Side;
        _mode = mode;
        _spec = Book.Rules.Rivals.GetValueOrDefault(level, Book.Rules.Rivals[Book.Rules.Autoplay]);
        var moves = Actions.Choices(t);
        if (moves.Count < 2) return moves.FirstOrDefault();
        if (t.Offers.Count > 0) return Preferences.Pick(engine, t, variations);
        // Discard private opponent information and the physical order of our own draw pile.
        t.Hands[1 - _side].Clear();
        t.Decks[1 - _side].Clear();
        t.Lists[1 - _side] = [];
        t.Decks[_side].Sort(StringComparer.Ordinal);
        t.Rng = 0;
        using var noise = new RandomNumberGenerator { Seed = (ulong)seed };
        _noise = noise;
        if (mode == "random") return moves[noise.RandiRange(0, moves.Count - 1)];
        bool immediate = mode is "rush_now" or "efficient";
        Move best = Move.EndTurn;
        double score = immediate ? 0 : Estimate(t, true);
        foreach (var move in moves)
        {
            if (move is Move.Pass) continue;
            double value = Search(t, move, immediate);
            if (!immediate) value += noise.RandfRange((float)-_spec.Noise, (float)_spec.Noise);
            if (value <= score) continue;
            score = value;
            best = move;
        }
        return best;
    }

    void Trial(Table t, Move move)
    {
        t.Rng = unchecked((long)_noise.State);
        _noise.Randi();
        engine.Submit(t, move);
        Calls++;
        while (t.Offers.Count > 0) engine.Submit(t, Preferences.Pick(engine, t, null));
    }

    double Estimate(Table t, bool ending = false) => _mode == "planner"
        ? t.Winner == _side ? Book.Rules.Goal + 105.0 : t.Hearts[_side] - t.Hearts[1 - _side]
        : Preferences.Estimate(Book, t, _side, ending);

    double Search(Table start, Move move, bool immediate)
    {
        double total = 0;
        int count = immediate ? 4 : _spec.Trials;
        for (int j = 0; j < count; j++)
        {
            var t = start.Copy();
            var dice = new RandomStream { State = unchecked((long)_noise.State) };
            dice.Shuffle(t.Decks[_side]);
            _noise.State = unchecked((ulong)dice.State);
            Trial(t, move);
            if (immediate)
            {
                double diff = t.Hearts[_side] - start.Hearts[_side] + start.Hearts[1 - _side] - t.Hearts[1 - _side];
                if (t.Beats > start.Beats && Actions.Choices(t).Count > 1) diff += .15;
                if (_mode == "efficient") diff /= Math.Max(.75, start.Beats - t.Beats);
                total += t.Winner == _side ? 500 : diff;
                continue;
            }
            double value = Estimate(t);
            if (t.Winner < 0)
            {
                var more = Actions.Choices(t);
                if (more.Count == 1)
                {
                    value = Estimate(t, true);
                    if (t.Beats > start.Beats && t.Hearts.SequenceEqual(start.Hearts)) return double.NegativeInfinity;
                }
                else if (_spec.Depth >= 2)
                    value += (Reply(t, more, _spec.Depth - 1) - value) * (_spec.Depth == 2 ? .69 : .86);
            }
            total += value;
        }
        return immediate ? total : total / count;
    }

    double Reply(Table current, List<Move> moves, int depth)
    {
        double best = Estimate(current, true);
        var shortlist = new List<(double Score, Table State)>();
        foreach (var m in moves)
        {
            if (m is Move.Pass) continue;
            var t = current.Copy();
            Trial(t, m);
            double v = Estimate(t);
            if (t.Winner >= 0) return v;
            if (depth == 1)
            {
                if (t.Beats > current.Beats && Actions.Choices(t).Count == 1) v = Estimate(t, true);
                best = Math.Max(best, v);
            }
            else shortlist.Add((v, t));
        }
        foreach (var (score, t) in shortlist.OrderByDescending(row => row.Score).Take(2))
        {
            var next = Actions.Choices(t);
            var future = next.Count > 1 ? Reply(t, next, depth - 1) : Estimate(t, true);
            best = Math.Max(best, score + (future - score) * .8);
        }
        return best;
    }
}
