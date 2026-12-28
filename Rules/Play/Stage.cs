namespace Encore.Rules;

public static class Stage
{
    public static Piece? Oldest(IEnumerable<Piece> stage, int except = -1) =>
        stage.Where(c => c.Uid != except).MinBy(c => c.Entered ?? c.Uid);

    public static void Place(Table t, Piece piece, int? slot = null)
    {
        piece.Entered = ++t.Arrivals;
        piece.Less = 0;
        t.Stage.Insert(Math.Min(slot ?? t.Stage.Count, t.Stage.Count), piece);
    }

    internal static Piece[] Targets(List<Piece> row, Piece singer, string selector, int target, ref RandomStream dice)
    {
        switch (selector)
        {
            case "pick":
            case "duo":
                int j = row.FindIndex(c => c.Uid == target);
                if (j < 0) return [];
                return selector == "duo" && j < row.Count - 1 ? [row[j], row[j + 1]] : [row[j]];
            case "oldest":
                return Oldest(row, singer.Uid) is { } first ? [first] : [];
            case "all":
                return [.. row];
            case "others":
            case "random_other":
                var rest = row.Where(c => c.Uid != singer.Uid).ToArray();
                return selector == "others" || rest.Length == 0 ? rest : [rest[dice.Index(rest.Length)]];
            case "neighbors":
            case "left":
            case "right":
                int i = row.IndexOf(singer);
                if (i < 0) return [];
                List<Piece> neighbors = [];
                if (i > 0 && selector != "right") neighbors.Add(row[i - 1]);
                if (i + 1 < row.Count && selector != "left") neighbors.Add(row[i + 1]);
                return [.. neighbors];
            case "ends" when row.Count >= 2:
                return [row[0], row[^1]];
            default:
                return [];
        }
    }
}
