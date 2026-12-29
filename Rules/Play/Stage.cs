namespace Encore.Rules;

public static class Stage
{
    public static Piece? Oldest(List<Piece> stage, int except = -1)
    {
        Piece? oldest = null;
        foreach (var c in stage)
            if (c.Uid != except && (oldest == null || c.Entered < oldest.Entered)) oldest = c;
        return oldest;
    }

    public static void Place(Table t, Piece piece, int? slot = null)
    {
        piece.Entered = ++t.Arrivals;
        piece.Less = 0;
        t.Stage.Insert(Math.Min(slot ?? t.Stage.Count, t.Stage.Count), piece);
    }

    internal static Piece[] Targets(Resolution resolution, Piece singer, Selector selector, int target)
    {
        var row = resolution.T.Stage;
        switch (selector)
        {
            case Selector.Pick:
            case Selector.Duo:
                int j = 0;
                while (j < row.Count && row[j].Uid != target) j++;
                if (j == row.Count) return [];
                return selector == Selector.Duo && j < row.Count - 1 ? [row[j], row[j + 1]] : [row[j]];
            case Selector.Oldest:
                return Oldest(row, singer.Uid) is { } first ? [first] : [];
            case Selector.All:
                return [.. row];
            case Selector.Others:
            case Selector.RandomOther:
                var rest = row.Where(c => c.Uid != singer.Uid).ToArray();
                return selector == Selector.Others || rest.Length == 0 ? rest : [rest[resolution.Dice.Next(rest.Length)]];
            case Selector.Neighbors:
            case Selector.Left:
            case Selector.Right:
                int i = row.IndexOf(singer);
                if (i < 0) return [];
                bool left = i > 0 && selector != Selector.Right;
                bool right = i + 1 < row.Count && selector != Selector.Left;
                if (left && right) return [row[i - 1], row[i + 1]];
                if (left) return [row[i - 1]];
                return right ? [row[i + 1]] : [];
            case Selector.Ends when row.Count >= 2:
                return [row[0], row[^1]];
            default:
                return [];
        }
    }
}
