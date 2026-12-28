namespace Encore.Rules;

public static class Deal
{
    public static Table New(RuleBook book, long seed, Band[] bands, int first, int dealFirst = 0)
    {
        var t = new Table
        {
            DealFirst = dealFirst,
            Side = first,
            Skills = [bands[0].Lead, bands[1].Lead],
            Leads = [bands[0].Lead, bands[1].Lead],
            Looks = [bands[0].Style ?? [], bands[1].Style ?? []],
            Lists = [bands[0].Cards, bands[1].Cards]
        };
        var dice = RandomStream.Seeded(seed);
        FillStage(book, t, ref dice, book.Rules.StartStage);
        for (int i = 0; i < 2; i++)
        {
            int seat = i ^ dealFirst;
            var deck = t.Decks[seat];
            deck.AddRange(t.Lists[seat]);
            dice.Shuffle(deck);
            for (int j = 0; j < book.Rules.Opening; j++)
                t.Hands[seat].Add(t.Make(Draw(deck)));
        }
        t.Rng = dice.State;
        return t;
    }

    internal static string Draw(List<string> deck)
    {
        string id = deck[^1];
        deck.RemoveAt(deck.Count - 1);
        return id;
    }

    internal static void FillStage(RuleBook book, Table table, ref RandomStream dice, int count)
    {
        var items = book.OpeningPool.ToList();
        dice.Shuffle(items);
        for (int i = 0; i < count; i++) Stage.Place(table, table.Make(items[i]));
    }
}
