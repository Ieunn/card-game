namespace Encore.Rules;

public sealed record Recording(string Signature, long Seed, int First, Band[] Bands, string Level)
{
    public List<Move> Moves { get; init; } = [];
    public int? DealFirst { get; init; }

    public bool Acceptable(RuleBook book) =>
        Signature == book.Signature && Seed is >= 0 and <= 4503599627370495 && First is 0 or 1
        && DealFirst is null or 0 or 1 && Bands.Length == 2 && Bands.All(b => b != null && book.ValidBand(b))
        && book.Rules.Rivals.ContainsKey(Level);

    // Preserve the deal order and opening choices when the second player reviews the match.
    public Recording ForSeat(int seat)
    {
        if (seat == 0) return this;
        var result = this with
        {
            First = 1 - First,
            DealFirst = 1 - (DealFirst ?? 0),
            Bands = [Bands[1], Bands[0]],
            Moves = [.. Moves]
        };
        if (Moves.FirstOrDefault() is Move.Open open)
            result.Moves[0] = new Move.Open(open.Right, open.Left);
        return result;
    }

    public Table? Restore(MatchEngine engine, int limit = -1, List<Table>? history = null)
    {
        if (!Acceptable(engine.Book) || Moves.Count > 1024 || limit > Moves.Count) return null;
        var table = Begin(engine.Book);
        int count = limit < 0 ? Moves.Count : limit;
        for (int i = 0; i < count; i++)
        {
            history?.Add(table.Copy());
            if (engine.Submit(table, Moves[i]) == null) return null;
        }
        return table;
    }

    public Table Begin(RuleBook book) => Deal.New(book, Seed, Bands, First, DealFirst ?? 0);
}
