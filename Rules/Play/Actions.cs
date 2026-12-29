namespace Encore.Rules;

public sealed class Actions(RuleBook book)
{
    public bool Locked(Table t) => t.Stage.Count == 0
        && t.Hands.All(h => h.Count >= book.Rules.HandLimit && h.All(c => !book[c.Id].Musician));

    public int Cost(Table t, Piece c, int owner = -1)
    {
        var d = book[c.Id];
        var discount = owner < 0 || owner == t.Side ? t.Rebate : t.Reserved;
        return d.Price(c.Less + discount.For(d.Musician));
    }

    public int Value(Piece c) => (book[c.Id].Value ?? 0) + c.Bonus;

    public int Allowance(Table t, int side) => Math.Min(book.Rules.Maximum,
        book.Rules.StartBeats[t.Turn % 2] + Math.Max(0, t.Rounds[side] - 1));

    public Target Need(Table t, int uid)
    {
        if (uid == 0)
        {
            var skill = book[t.Skills[t.Side]];
            if (skill.NeedsSpace && t.Hands[t.Side].Count >= book.Rules.HandLimit)
                return Target.Fullhand;
            return skill.Target;
        }
        return t.Find(uid) is { } piece ? Need(t, piece) : Target.Invalid;
    }

    Target Need(Table t, Piece piece)
    {
        var d = book[piece.Id];
        return d.Does("repeat") && t.Last != "" ? book[t.Last].Target : d.Target;
    }

    static int[] StageIds(List<Piece> row, int count)
    {
        var ids = new int[count];
        for (int i = 0; i < count; i++) ids[i] = row[i].Uid;
        return ids;
    }

    public static ReadOnlySpan<int> Options(Table t, Target key) => key switch
    {
        Target.Stage => StageIds(t.Stage, t.Stage.Count),
        Target.Pair when t.Stage.Count > 1 => StageIds(t.Stage, t.Stage.Count - 1),
        Target.StageAny when t.Stage.Count > 0 => [0],
        Target.Opposing when t.Hearts[1 - t.Side] > 0 => [0],
        Target.Played when t.Played > 0 => [0],
        Target.Past when t.Past.Count > 0 => [0],
        Target.Ends when t.Stage.Count > 1 => [0],
        Target.History when t.Last.Length > 0 => [0],
        Target.None => [0],
        _ => []
    };

    public static bool ValidRedraw(Table t, int seat, ReadOnlySpan<int> choices)
    {
        int count = t.Hands[seat].Count;
        for (int i = 0; i < choices.Length; i++)
            if ((uint)choices[i] >= (uint)count || choices[..i].Contains(choices[i])) return false;
        return true;
    }

    public bool Legal(Table t, Move? move)
    {
        if (t.Winner != -1) return false;
        if (t.Opening)
            return move is Move.Open o && ValidRedraw(t, 0, o.Left) && ValidRedraw(t, 1, o.Right);
        if (t.Offers.Count > 0)
            return move is Move.Pick pick && t.Offers[0].Ids.Contains(pick.Id);
        if (move is Move.Pass) return true;
        if (move is not Move.Play play) return false;
        if (play.Slot is { } slot &&
            (slot < 0 || slot > Math.Min(book.Rules.StageSize - 1, t.Stage.Count)
               || !t.Hands[t.Side].Any(c => c.Uid == play.Uid && book[c.Id].Musician))) return false;
        if (play.Uid == 0)
        {
            if (t.Used || book[t.Skills[t.Side]].Cost > t.Beats) return false;
        }
        else if (t.Find(play.Uid) is not { } c || Cost(t, c) > t.Beats) return false;
        return Options(t, Need(t, play.Uid)).Contains(play.Target);
    }

    // The bot can collapse interchangeable copies. A player may still select either physical card.
    public List<Move> Choices(Table t, List<Move>? buffer = null)
    {
        var moves = buffer ?? [];
        moves.Clear();
        if (t.Winner >= 0 || t.Opening) return moves;
        if (t.Offers.Count > 0)
        {
            foreach (var id in t.Offers[0].Ids) moves.Add(new Move.Pick(id));
            return moves;
        }
        bool alignment = false;
        foreach (var c in t.Stage) alignment |= book[c.Id].Positional;
        var hand = t.Hands[t.Side];
        for (int i = 0; i < hand.Count; i++)
        {
            var c = hand[i];
            if (Cost(t, c) > t.Beats || Duplicate(hand, i)) continue;
            var d = book[c.Id];
            Add(c.Uid, Need(t, c), d.Musician && (alignment || d.Positional));
        }
        foreach (var c in t.Stage)
            if (Cost(t, c) <= t.Beats) Add(c.Uid, Need(t, c), false);
        if (!t.Used && book[t.Skills[t.Side]].Cost <= t.Beats) Add(0, Need(t, 0), false);
        moves.Add(Move.EndTurn);
        return moves;

        void Add(int uid, Target need, bool slots)
        {
            foreach (var target in Options(t, need))
            {
                moves.Add(new Move.Play(uid, target));
                if (slots)
                    for (int i = 0; i < Math.Min(t.Stage.Count, book.Rules.StageSize - 1); i++)
                        moves.Add(new Move.Play(uid, target, i));
            }
        }
    }

    static bool Duplicate(List<Piece> hand, int index)
    {
        var c = hand[index];
        for (int i = 0; i < index; i++)
            if (hand[i].Id == c.Id && hand[i].Bonus == c.Bonus && hand[i].Less == c.Less) return true;
        return false;
    }
}
