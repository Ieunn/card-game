namespace Encore.Rules;

public static class Audience
{
    // Put the viewer at seat 0. The public stage keeps the same left-to-right ordering for both players.
    static Snapshot Orient(Snapshot raw, int seat)
    {
        T[] Pair<T>(T[] values) => [values[seat], values[1 - seat]];
        return raw with
        {
            Hands = [raw.Hands[seat], new Piece?[raw.Hands[1 - seat].Length]],
            Hearts = Pair(raw.Hearts),
            Leads = Pair(raw.Leads),
            Looks = Pair(raw.Looks),
            Skills = Pair(raw.Skills),
            Rounds = Pair(raw.Rounds),
            Base = Pair(raw.Base),
            Remaining = Pair(raw.Remaining),
            Side = raw.Side ^ seat,
            Winner = raw.Winner < 0 ? -1 : raw.Winner ^ seat,
            Decks = null,
            Offers = null
        };
    }

    public static Snapshot ForSeat(Table table, int seat) => Orient(Snapshot.Capture(table), seat) with
    {
        Decks = [table.Decks[seat].Order(StringComparer.Ordinal).ToArray(), []],
        Offers = seat == table.Side ? [.. table.Offers] : []
    };

    public static Frame[] Frames(IEnumerable<Frame> frames, int seat) =>
        frames.Select(f => f with
        {
            Side = f.Side ^ seat,
            View = Orient(f.View, seat),
            Card = f.Kind == "draw" && f.Side != seat ? new { } : f.Card,
            Targets = f.Targets != null && f.Side != seat ? [] : f.Targets
        }).ToArray();
}
