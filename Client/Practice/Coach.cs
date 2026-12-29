using Encore.Rules;

namespace Encore.Client;

// Searches never receive a live table. Trial randomness is independent of the actual deal.
internal sealed class Coach(MatchEngine game, PracticeSettings settings, Random dice)
{
    readonly Preferences _score = new(game, settings, dice);

    public int[] Mulligan(Table t, int side)
    {
        var keep = new HashSet<string>();
        List<int> redraw = [];
        var hand = t.Hands[side];
        var weights = settings.Mulligan;
        for (int i = 0; i < hand.Count; i++)
        {
            var id = hand[i].Id;
            var d = game.Book[id];
            bool duplicate = !keep.Add(id);
            if (d.Cost > game.Book.Rules.StartBeats[0] + weights.ExtraCost && !d.Does("cut")
                || duplicate && d.Cost > weights.DuplicateCost
                || d.Target is Target.History or Target.Opposing or Target.Played) redraw.Add(i);
        }
        return [.. redraw];
    }

    public Task<Move> Plan(Table table, string level)
    {
        var sample = Sample(table);
        return Task.Run(() => Choose(sample, settings.Rivals[level]));
    }

    public static Table Sample(Table table)
    {
        var t = table.Copy();
        int other = 1 - t.Side;
        t.Hands[other].Clear();
        t.Decks[other].Clear();
        t.Lists[other] = [];
        return t;
    }

    internal Move Choose(Table sample, Rival spec)
    {
        var moves = game.Actions.Choices(sample);
        if (moves.Count == 1) return moves[0];
        if (sample.Offers.Count > 0) return _score.Pick(sample);
        var layers = new Layer[spec.Depth];
        for (int i = 0; i < layers.Length; i++) layers[i] = new(settings.Width);
        Move best = Move.EndTurn;
        double score = _score.Estimate(sample, true);
        foreach (var move in moves)
        {
            if (move is Move.Pass) continue;
            double value = Search(sample, move, spec, layers) + (2 * dice.NextDouble() - 1) * spec.Noise;
            if (value <= score) continue;
            score = value;
            best = move;
        }
        return best;
    }

    void Trial(Table dest, Table start, Move move, bool shuffle = false)
    {
        dest.CopyFrom(start);
        if (shuffle) dice.Shuffle(dest.Decks[dest.Side]);
        game.Simulate(dest, move, dice.Next());
        while (dest.Offers.Count > 0) game.Submit(dest, _score.Pick(dest));
    }

    double Search(Table start, Move move, Rival spec, Layer[] layers)
    {
        var root = layers[0];
        var t = root.Work;
        double total = 0;
        for (int j = 0; j < spec.Trials; j++)
        {
            Trial(t, start, move, shuffle: true);
            double value = _score.Estimate(t, false);
            if (t.Winner < 0)
            {
                var choices = game.Actions.Choices(t, root.Moves);
                if (choices.Count == 1)
                {
                    value = _score.Estimate(t, true);
                    if (t.Beats > start.Beats && t.Hearts.AsSpan().SequenceEqual(start.Hearts))
                        return double.NegativeInfinity;
                }
                else if (layers.Length > 1)
                    value += (Reply(t, choices, layers, 1) - value) * spec.Blend;
            }
            total += value;
        }
        return total / spec.Trials;
    }

    double Reply(Table current, List<Move> moves, Layer[] layers, int depth)
    {
        var layer = layers[depth];
        layer.Best.Clear();
        double best = _score.Estimate(current, true);
        foreach (var m in moves)
        {
            if (m is Move.Pass) continue;
            var t = layer.Work;
            Trial(t, current, m);
            double v = _score.Estimate(t, false);
            if (t.Winner >= 0) return v;
            if (depth + 1 == layers.Length)
            {
                if (t.Beats > current.Beats && game.Actions.Choices(t, layer.Moves).Count == 1)
                    v = _score.Estimate(t, true);
                best = Math.Max(best, v);
            }
            else layer.Consider(v);
        }
        foreach (var (score, t) in layer.Best)
        {
            var next = game.Actions.Choices(t, layer.Moves);
            var future = next.Count > 1 ? Reply(t, next, layers, depth + 1) : _score.Estimate(t, true);
            best = Math.Max(best, score + (future - score) * settings.Continuation);
        }
        return best;
    }

    // One working table per depth. Keep only the best continuations, in stable tie order.
    sealed class Layer(int width)
    {
        public Table Work { get; } = new();
        public List<Move> Moves { get; } = [];
        public List<(double Score, Table State)> Best { get; } = new(width);
        readonly Table?[] _slots = new Table[width];

        public void Consider(double score)
        {
            int index = 0;
            while (index < Best.Count && Best[index].Score >= score) index++;
            if (index >= width) return;
            Table next;
            if (Best.Count == width)
            {
                next = Best[^1].State;
                Best.RemoveAt(width - 1);
            }
            else next = _slots[Best.Count] ??= new Table();
            next.CopyFrom(Work);
            Best.Insert(index, (score, next));
        }
    }
}
