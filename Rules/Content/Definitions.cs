namespace Encore.Rules;

public enum Trigger { Sing, Arrival, Exit, Farewell, Record, Coin, Encore, Held, WaitExit, Debut }
public enum Condition { Always, Third, First, Behind, Pair, Solo, Full, Empty }
public enum Scale { Once, Stage, Played, Musicians, Others, Big, Hand }
public enum Selector { None, Pick, Duo, All, Others, Oldest, Neighbors, Left, Right, Ends, RandomOther }
public enum Target { None, Stage, Pair, History, Opposing, StageAny, Played, Past, Ends, Fullhand, Invalid }
public enum Pool { All, Singer, Record, Spins }
public enum Origin { Pool, Deck }

public sealed record Effect
{
    public required string Op { get; init; }
    public Trigger On { get; init; }
    public Selector To { get; init; }
    public Condition When { get; init; }
    public Scale Per { get; init; }
    public Origin From { get; init; }
    public Pool Pool { get; init; }
    public int N { get; init; } = 1;
    public int? Flip { get; init; }
    public int? Price { get; init; }
    public int MinCost { get; init; }
    public int Less { get; init; }
}

public sealed record Definition
{
    public required int Cost { get; init; }
    public int? Value { get; init; }
    public string Genre { get; init; } = "";
    public Target Target { get; init; }
    public string[] Talents { get; init; } = [];
    public int Lucky { get; init; }
    public bool NeedsSpace { get; init; }
    public Effect[] Effects { get; init; } = [];

    public bool Musician => Value.HasValue;
    public int Price(int discount) => Math.Max(0, Cost - discount);
    public bool Positional => Array.Exists(Effects, e => e.To is Selector.Left or Selector.Right or Selector.Neighbors or Selector.Ends);
    public bool Does(string op)
    {
        foreach (var e in Effects)
            if (e.Op == op) return true;
        return false;
    }

    public bool Responds(Trigger trigger)
    {
        foreach (var e in Effects)
            if (e.On == trigger) return true;
        return false;
    }
}
