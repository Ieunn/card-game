namespace Encore.Rules;

// A frame freezes visible information at the time of an event. Later effects mutate Table.
public sealed record Snapshot
{
    public required Piece[] Stage { get; init; }
    public required Piece?[][] Hands { get; init; }
    public required int[] Hearts { get; init; }
    public required string[] Leads { get; init; }
    public required Dictionary<string, string>[] Looks { get; init; }
    public required string[] Skills { get; init; }
    public required string[] Past { get; init; }
    public int Turn { get; init; }
    public int Side { get; init; }
    public int Beats { get; init; }
    public bool Opening { get; init; }
    public required int[] Rounds { get; init; }
    public int Played { get; init; }
    public bool Used { get; init; }
    public required Discount Rebate { get; init; }
    public required Discount Reserved { get; init; }
    public required string Last { get; init; }
    public required int[] Base { get; init; }
    public int Winner { get; init; }
    public required int[] Remaining { get; init; }
    public string[][]? Decks { get; init; }
    public Offer[]? Offers { get; init; }

    public static Snapshot Capture(Table t) => new()
    {
        Stage = t.Stage.Select(x => x with { }).ToArray(),
        Hands = t.Hands.Select(hand => hand.Select(x => x with { }).ToArray()).ToArray(),
        Hearts = [.. t.Hearts],
        Leads = t.Leads,
        Looks = t.Looks,
        Skills = [.. t.Skills],
        Past = [.. t.Past],
        Turn = t.Turn,
        Side = t.Side,
        Beats = t.Beats,
        Opening = t.Opening,
        Rounds = [.. t.Rounds],
        Played = t.Played,
        Used = t.Used,
        Rebate = t.Rebate with { },
        Reserved = t.Reserved with { },
        Last = t.Last,
        Base = [.. t.Base],
        Winner = t.Winner,
        Remaining = [t.Decks[0].Count, t.Decks[1].Count]
    };
}

public sealed record Frame(string Kind, int Side, object Card, Snapshot View)
{
    public int? Target { get; init; }
    public int? Paid { get; init; }
    public int? N { get; init; }
    public bool? Steal { get; init; }
    public bool? BaseScore { get; init; }
    public bool? Hit { get; init; }
    public bool? Hold { get; init; }
    public bool? Lucky { get; init; }
    public string? Pool { get; init; }
    public int[]? Targets { get; init; }
}
