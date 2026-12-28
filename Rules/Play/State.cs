namespace Encore.Rules;

public sealed record Piece(string Id, [property: System.Text.Json.Serialization.JsonPropertyOrder(-1)] int Uid)
{
    public int Bonus { get; set; }
    public int Less { get; set; }
    public int? Entered { get; set; }
}

public sealed record Offer(string Source, string[] Ids, int Less, string? Kind = null);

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

// This type includes hidden information. Network code sends only the results of Audience.ForSeat.
public sealed class Table
{
    public int Serial { get; set; }
    public int Arrivals { get; set; }
    public int DealFirst { get; set; }
    public string[] Skills { get; set; } = [];
    public List<Piece> Stage { get; set; } = [];
    public List<Piece>[] Hands { get; set; } = [[], []];
    public List<string>[] Decks { get; set; } = [[], []];
    public string[][] Lists { get; set; } = [[], []];
    public Dictionary<string, string>[] Looks { get; set; } = [[], []];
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
    public int? OfferLess { get; set; }
    public List<string> Past { get; set; } = [];
    public string Last { get; set; } = "";
    public List<int> Lucky { get; set; } = [];
    public long Rng { get; set; }
    public int[] Base { get; set; } = [0, 0];
    public int[] Peak { get; set; } = [0, 0];
    public int Previous { get; set; }
    public int[] Reshuffles { get; set; } = [0, 0];

    public Piece Make(string id, int less = 0, int bonus = 0) =>
        new(id, ++Serial) { Less = less, Bonus = bonus };

    public Piece? Find(int uid) =>
        Hands[Side].Find(c => c.Uid == uid) ?? Stage.Find(c => c.Uid == uid);

    public Table Copy()
    {
        var t = (Table)MemberwiseClone();
        t.Skills = [.. Skills];
        t.Stage = Stage.ConvertAll(c => c with { });
        t.Hands = [Hands[0].ConvertAll(c => c with { }), Hands[1].ConvertAll(c => c with { })];
        t.Decks = [[.. Decks[0]], [.. Decks[1]]];
        t.Hearts = [.. Hearts];
        t.Rounds = [.. Rounds];
        t.Rebate = Rebate with { };
        t.Reserved = Reserved with { };
        t.Offers = [.. Offers];
        t.Past = [.. Past];
        t.Lucky = [.. Lucky];
        t.Base = [.. Base];
        t.Peak = [.. Peak];
        t.Reshuffles = [.. Reshuffles];
        return t;
    }
}
