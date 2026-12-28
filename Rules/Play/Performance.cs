namespace Encore.Rules;

internal sealed class Performance(Resolution r)
{
    Table T => r.T;
    readonly HashSet<int> _singing = [];
    bool _reviving;

    public void Join(Piece c, int? slot = null)
    {
        if (r.Exhausted) return;
        // A farewell may itself admit a musician before this entry resolves.
        while (T.Stage.Count >= r.Book.Rules.StageSize) Leave(Stage.Oldest(T.Stage)!);
        Stage.Place(T, c, slot);
        r.Emit("enter", c);
        r.Notify("arrival", c);
        if (T.Stage.Contains(c)) r.Fire(c, "debut");
        Sing(c);
    }

    public void Leave(Piece c)
    {
        if (!T.Stage.Remove(c)) return;
        T.Past.Add(c.Id);
        foreach (var item in T.Hands[T.Side].ToArray()) r.Fire(item, "wait_exit");
        r.Emit("exit", c);
        r.Fire(c, "exit");
        r.Notify("farewell", c);
    }

    public void Sing(Piece c, bool again = false)
    {
        if (r.Exhausted || !T.Stage.Contains(c) || !_singing.Add(c.Uid)) return;
        if (again) r.Emit("encore", c);
        r.Score(r.Actions.Value(c), c, baseScore: true);
        r.Fire(c, "sing");
        if (again) r.Fire(c, "encore");
        _singing.Remove(c.Uid);
    }

    public void Revive()
    {
        if (_reviving || T.Past.Count == 0) return;
        _reviving = true;
        Join(T.Make(Deal.Draw(T.Past)));
        _reviving = false;
    }

    public void Summon(Effect fx)
    {
        r.Random = true;
        var pool = r.Book.Candidates(T.Leads[T.Side], fx.Pool ?? "singer", fx.Price ?? -1);
        if (pool.Count == 0) return;
        for (int i = 0; i < fx.N; i++)
        {
            string id;
            if (fx.From == "deck")
            {
                var deck = T.Decks[T.Side];
                int at = deck.FindLastIndex(pool.Contains);
                if (at < 0) return;
                id = deck[at];
                deck.RemoveAt(at);
            }
            else id = pool[r.Dice.Index(pool.Count)];
            Join(T.Make(id));
        }
    }
}
