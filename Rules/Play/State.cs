namespace Encore.Rules;

public sealed class Piece(string id, int uid)
{
    public string Id { get; private set; } = id;
    public int Uid { get; private set; } = uid;
    public int Bonus { get; set; }
    public int Less { get; set; }
    public int? Entered { get; set; }

    internal void CopyFrom(Piece card) =>
        (Id, Uid, Bonus, Less, Entered) = (card.Id, card.Uid, card.Bonus, card.Less, card.Entered);
}

public sealed record Offer(string[] Ids, int Less, bool Talent = false);

public sealed record Discount
{
    public int Singer { get; set; }
    public int Record { get; set; }
    public int For(bool musician) => musician ? Singer : Record;
    public void Consume(bool musician)
    {
        if (musician) Singer = 0;
        else Record = 0;
    }
}

// Only the authority owns a live table. A search or undo checkpoint owns its own mutable state.
public sealed class Table
{
    public int Serial { get; set; }
    public int Arrivals { get; set; }
    public string[] Skills { get; set; } = new string[2];
    public List<Piece> Stage { get; set; } = [];
    public List<Piece>[] Hands { get; set; } = [[], []];
    public List<string>[] Decks { get; set; } = [[], []];
    public string[][] Lists { get; set; } = [[], []];
    public string[] Leads { get; set; } = [];
    public int[] Hearts { get; set; } = [0, 0];
    public int Turn { get; set; }
    public int Side { get; set; }
    public int Beats { get; set; }
    public int[] Rounds { get; set; } = [0, 0];
    public bool Used { get; set; }
    public int Played { get; set; }
    public int Winner { get; set; } = -1;
    public bool Opening { get; set; } = true;
    public Discount Rebate { get; set; } = new();
    public Discount Reserved { get; set; } = new();
    public List<Offer> Offers { get; set; } = [];
    public List<string> Past { get; set; } = [];
    public string Last { get; set; } = "";
    public List<int> Lucky { get; set; } = [];
    public int Rng { get; set; }
    public int[] Base { get; set; } = [0, 0];

    public Piece Make(string id, int less = 0, int bonus = 0) =>
        new(id, ++Serial) { Less = less, Bonus = bonus };

    public Piece? Find(int uid)
    {
        foreach (var c in Hands[Side])
            if (c.Uid == uid) return c;
        foreach (var c in Stage)
            if (c.Uid == uid) return c;
        return null;
    }

    public Table Copy()
    {
        var copy = new Table();
        copy.CopyFrom(this);
        return copy;
    }

    // Simulations reuse their own destination per search depth. Deck recipes and offers
    // are immutable throughout a match. A hand, stage or draw pile never aliases the source.
    public void CopyFrom(Table source)
    {
        Serial = source.Serial;
        Arrivals = source.Arrivals;
        Leads = source.Leads;
        Turn = source.Turn;
        Side = source.Side;
        Beats = source.Beats;
        Used = source.Used;
        Played = source.Played;
        Winner = source.Winner;
        Opening = source.Opening;
        Last = source.Last;
        Rng = source.Rng;
        (Rebate.Singer, Rebate.Record) = (source.Rebate.Singer, source.Rebate.Record);
        (Reserved.Singer, Reserved.Record) = (source.Reserved.Singer, source.Reserved.Record);
        for (int seat = 0; seat < 2; seat++)
        {
            Skills[seat] = source.Skills[seat];
            Lists[seat] = source.Lists[seat];
            Hearts[seat] = source.Hearts[seat];
            Base[seat] = source.Base[seat];
            Rounds[seat] = source.Rounds[seat];
            CopyPieces(source.Hands[seat], Hands[seat]);
            Replace(source.Decks[seat], Decks[seat]);
        }
        CopyPieces(source.Stage, Stage);
        Replace(source.Offers, Offers);
        Replace(source.Past, Past);
        Replace(source.Lucky, Lucky);
    }

    static void Replace<T>(List<T> source, List<T> dest)
    {
        dest.Clear();
        dest.AddRange(source);
    }

    static void CopyPieces(List<Piece> source, List<Piece> dest)
    {
        if (dest.Count > source.Count) dest.RemoveRange(source.Count, dest.Count - source.Count);
        for (int i = 0; i < source.Count; i++)
        {
            if (i == dest.Count) dest.Add(new(source[i].Id, source[i].Uid));
            dest[i].CopyFrom(source[i]);
        }
    }
}
