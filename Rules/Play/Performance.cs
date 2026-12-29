namespace Encore.Rules;

public sealed class Performance(Resolution r)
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
        r.Notify(Trigger.Arrival, c);
        if (T.Stage.Contains(c)) r.Fire(c, Trigger.Debut);
        Sing(c);
    }

    public void Leave(Piece c)
    {
        if (!T.Stage.Remove(c)) return;
        T.Past.Add(c.Id);
        r.Notify(Trigger.WaitExit);
        r.Emit("exit", c);
        r.Fire(c, Trigger.Exit);
        r.Notify(Trigger.Farewell, c);
    }

    public void Sing(Piece c, bool again = false)
    {
        if (r.Exhausted || !T.Stage.Contains(c) || !_singing.Add(c.Uid)) return;
        if (again) r.Emit("encore", c);
        r.Score(r.Actions.Value(c), c);
        r.Fire(c, Trigger.Sing);
        if (again) r.Fire(c, Trigger.Encore);
        _singing.Remove(c.Uid);
    }

    public void Revive()
    {
        if (_reviving || T.Past.Count == 0) return;
        _reviving = true;
        Join(T.Make(Deal.Draw(T.Past)));
        _reviving = false;
    }

    public void Summon(Effect fx, int count)
    {
        var pool = r.Book.Candidates(T.Leads[T.Side], Pool.Singer, fx.Price);
        if (pool.Count == 0) return;
        for (int i = 0; i < count; i++)
        {
            string id;
            if (fx.From == Origin.Deck)
            {
                var deck = T.Decks[T.Side];
                int at = deck.FindLastIndex(pool.Contains);
                if (at < 0) return;
                id = deck[at];
                deck.RemoveAt(at);
            }
            else id = pool[r.Dice.Next(pool.Count)];
            Join(T.Make(id));
        }
    }
}
