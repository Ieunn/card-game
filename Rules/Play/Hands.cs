namespace Encore.Rules;

internal sealed class Hands(Resolution r)
{
    Table T => r.T;
    int Side => T.Side;
    List<Piece> Hand => T.Hands[Side];
    List<string> Deck => T.Decks[Side];
    bool Full => Hand.Count + T.Offers.Count >= r.Book.Rules.HandLimit;

    public void Open(Move.Open move)
    {
        for (int i = 0; i < 2; i++)
        {
            int s = i ^ T.DealFirst;
            var selected = s == 0 ? move.Left : move.Right;
            if (selected.Length == 0) continue;
            List<string> removed = [];
            foreach (int index in selected)
            {
                removed.Add(T.Hands[s][index].Id);
                T.Hands[s][index] = T.Make(Deal.Draw(T.Decks[s]));
            }
            T.Decks[s].AddRange(removed);
            r.Dice.Shuffle(T.Decks[s]);
        }
        T.Opening = false;
    }

    public void Give(string id, int less = 0, int bonus = 0)
    {
        if (Full) { r.Emit("full"); return; }
        var c = T.Make(id, less, bonus);
        Hand.Add(c);
        r.Emit("draw", c);
    }

    public void Draw(int n, bool refill = false)
    {
        for (int i = 0; i < n && !Full; i++)
        {
            if (Deck.Count == 0)
            {
                if (!refill) return;
                Deck.AddRange(T.Lists[Side]);
                r.Dice.Shuffle(Deck);
                T.Reshuffles[Side]++;
            }
            Give(Deal.Draw(Deck));
        }
    }

    public void Choose(Piece c, Effect fx, int n)
    {
        if (Full) return;
        var items = r.Book.Candidates(T.Leads[Side], fx.Pool!, fx.Price ?? -1).ToList();
        r.Random = true;
        r.Dice.Shuffle(items);
        if (items.Count == 0) return;
        T.Offers.Add(new(c.Id, items.Take(n).ToArray(), fx.Less ?? 0));
        T.OfferLess = T.Offers[0].Less;
    }

    public void Scout(Effect fx, int n)
    {
        for (int i = Deck.Count - 1; i >= 0 && n > 0 && !Full; i--)
        {
            var d = r.Book[Deck[i]];
            if (!d.Musician || d.Cost < fx.MinCost || (fx.Price.HasValue && d.Cost != fx.Price)) continue;
            string id = Deck[i];
            Deck.RemoveAt(i);
            Give(id, fx.Less ?? 0);
            n--;
        }
    }

    public void Gift(Effect fx, int n)
    {
        var pool = r.Book.Candidates(T.Leads[Side], fx.Pool!);
        r.Random = true;
        if (pool.Count > 0)
            for (int i = 0; i < n; i++) Give(pool[r.Dice.Index(pool.Count)]);
    }

    public void Boost(Piece source, int n, int minimum)
    {
        List<int> ids = [];
        foreach (var c in Hand)
        {
            var def = r.Book[c.Id];
            if (!def.Musician || def.Cost < minimum) continue;
            c.Bonus += n;
            ids.Add(c.Uid);
        }
        if (ids.Count > 0) r.Emit("boost", source, n, targets: [.. ids]);
    }
}
