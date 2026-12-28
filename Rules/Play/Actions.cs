namespace Encore.Rules;

public sealed class Actions(RuleBook book)
{
    public bool Locked(Table t) => t.Stage.Count == 0
        && t.Hands.All(h => h.Count >= book.Rules.HandLimit && h.All(c => !book[c.Id].Musician));

    public int Cost(Table t, Piece c, int owner = -1)
    {
        var d = book[c.Id];
        var discount = owner < 0 || owner == t.Side ? t.Rebate : t.Reserved;
        return Math.Max(0, d.Cost - c.Less - discount.For(d.Musician));
    }

    public int Value(Piece c) => (book[c.Id].Value ?? 0) + c.Bonus;

    public int Allowance(Table t, int side) => Math.Min(book.Rules.Maximum,
        book.Rules.StartBeats[t.Turn % 2] + Math.Max(0, t.Rounds[side] - 1));

    public string Need(Table t, int uid)
    {
        if (uid == 0)
        {
            var skill = book[t.Skills[t.Side]];
            if (t.Hands[t.Side].Count >= book.Rules.HandLimit && (skill.Does("bounce") || skill.Does("choose")))
                return "fullhand";
            return skill.Target;
        }
        if (t.Find(uid) is not { } piece) return "invalid";
        var d = book[piece.Id];
        return d.Does("repeat") && t.Last != "" ? book[t.Last].Target : d.Target;
    }

    public static int[] Options(Table t, string key) => key switch
    {
        "stage" => t.Stage.Select(c => c.Uid).ToArray(),
        "pair" => t.Stage.SkipLast(1).Select(c => c.Uid).ToArray(),
        "stage_any" when t.Stage.Count > 0 => [0],
        "opposing" when t.Hearts[1 - t.Side] > 0 => [0],
        "played" when t.Played > 0 => [0],
        "past" when t.Past.Count > 0 => [0],
        "ends" when t.Stage.Count > 1 => [0],
        "history" when t.Last.Length > 0 => [0],
        "" => [0],
        _ => []
    };

    public static bool ValidRedraw(Table t, int seat, int[] choices) =>
        choices.Length <= t.Hands[seat].Count && choices.All(i => (uint)i < (uint)t.Hands[seat].Count)
        && choices.Distinct().Count() == choices.Length;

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
    public List<Move> Choices(Table t)
    {
        List<Move> moves = [];
        if (t.Winner >= 0 || t.Opening) return moves;
        if (t.Offers.Count > 0) return t.Offers[0].Ids.Select(id => (Move)new Move.Pick(id)).ToList();
        var seen = new HashSet<(string, int, int)>();
        bool alignment = t.Stage.Any(c => book[c.Id].Positional);
        foreach (var c in t.Hands[t.Side])
        {
            if (Cost(t, c) > t.Beats || !seen.Add((c.Id, c.Bonus, c.Less))) continue;
            var d = book[c.Id];
            Add(c.Uid, d.Musician && (alignment || d.Positional));
        }
        foreach (var c in t.Stage)
            if (Cost(t, c) <= t.Beats) Add(c.Uid, false);
        if (!t.Used && book[t.Skills[t.Side]].Cost <= t.Beats) Add(0, false);
        moves.Add(Move.EndTurn);
        return moves;

        void Add(int uid, bool slots)
        {
            foreach (var target in Options(t, Need(t, uid)))
            {
                moves.Add(new Move.Play(uid, target));
                if (slots)
                    for (int i = 0; i < Math.Min(t.Stage.Count, book.Rules.StageSize - 1); i++)
                        moves.Add(new Move.Play(uid, target, i));
            }
        }
    }
}
