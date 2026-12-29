using Encore.Rules;

namespace Encore.Client;

// Only the local practice opponent uses this search. It submits ordinary moves to the same engine.
internal sealed class Coach(MatchEngine engine)
{
    RuleBook Book => engine.Book;
    Actions Actions => engine.Actions;
    Rival _spec = null!;
    int _side;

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

    public Move? Choose(Table t, string level)
    {
        _side = t.Side;
        _spec = Book.Rules.Rivals[level];
        var moves = Actions.Choices(t);
        if (moves.Count < 2) return moves.FirstOrDefault();
        if (t.Offers.Count > 0) return Preferences.Pick(engine, t);
        // Discard private opponent information and the physical order of our own draw pile.
        t.Hands[1 - _side].Clear();
        t.Decks[1 - _side].Clear();
        t.Lists[1 - _side] = [];
        Move best = Move.EndTurn;
        double score = Estimate(t, true);
        foreach (var move in moves)
        {
            if (move is Move.Pass) continue;
            double value = Search(t, move) + (2 * Random.Shared.NextDouble() - 1) * _spec.Noise;
            if (value <= score) continue;
            score = value;
            best = move;
        }
        return best;
    }

    void Trial(Table t, Move move)
    {
        t.Rng = Random.Shared.Next();
        engine.Submit(t, move);
        while (t.Offers.Count > 0) engine.Submit(t, Preferences.Pick(engine, t));
    }

    double Estimate(Table t, bool ending = false) => Preferences.Estimate(Book, t, _side, ending);

    double Search(Table start, Move move)
    {
        double total = 0;
        for (int j = 0; j < _spec.Trials; j++)
        {
            var t = start.Copy();
            Random.Shared.Shuffle(t.Decks[_side]);
            Trial(t, move);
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
        return total / _spec.Trials;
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
