using Encore.Rules;
using Map = Godot.Collections.Dictionary;

namespace Encore.Client;

internal static class Preferences
{
    public static double Estimate(RuleBook book, Table t, int side, bool ending)
    {
        if (t.Winner == side) return book.Rules.Goal + 105.0;
        int theirs = t.Hearts[1 - side];
        double score = t.Hearts[side] - .85 * theirs - .23 * Math.Max(0, theirs + 13 - book.Rules.Goal);
        if (t.Winner >= 0) return score;
        int beats = ending ? 0 : t.Beats;
        score += beats * 1.73;
        double gifted = 0, best = 0;
        foreach (var c in t.Stage)
        {
            var d = book[c.Id];
            double extra = d.Value!.Value + c.Bonus - d.Cost * 1.62;
            if (d.Responds("exit")) extra += 2.2;
            if (d.Responds("record") || d.Responds("arrival") || d.Responds("farewell")) extra += 1.2;
            if (d.Does("echo") && t.Stage.Count > 1) extra += 3;
            gifted += Math.Max(0, extra);
            best = Math.Max(best, extra);
        }
        score -= (.16 * gifted + .28 * best) * (beats > 1 ? .38 : beats == 1 ? .78 : 1);
        var hand = t.Hands[side];
        if (t.Stage.Count == 0 && hand.Count == book.Rules.HandLimit && hand.Any(c => book[c.Id].Musician))
            score -= 6;
        score += .34 * Math.Min(5, hand.Count);
        foreach (var c in hand)
        {
            score += c.Less * .7 + c.Bonus * .44;
            var d = book[c.Id];
            if (d.Does("beats") && d.Cost == 0) score += 1.48;
            if (d.Does("grow")) score += .55;
        }
        return score + 1.09 * (t.Rebate.Singer + t.Rebate.Record);
    }

    public static Move.Pick Pick(MatchEngine engine, Table t, Map? variations)
    {
        var offer = t.Offers[0];
        return new(offer.Ids.MaxBy(id => offer.Kind == "talent"
            ? Talent(engine, t, id) + (variations?[id].AsDouble() ?? 0)
            : Card(engine.Book[id], Math.Max(0, engine.Book[id].Cost - offer.Less), t))!);
    }

    static double Card(Definition d, int cost, Table t)
    {
        double score = (d.Value ?? 1) - cost * 1.32;
        if (cost <= t.Beats) score += 1.02;
        if (d.Does("echo") && t.Stage.Count > 0) score += 2;
        if (d.Does("beats")) score += 1.5;
        if (d.Does("gain") || d.Does("steal")) score += 1.35;
        if (d.Does("grow") || d.Does("cut")) score += 2;
        if (d.Does("cash") && t.Stage.Count > 0) score += 2.4;
        return score;
    }

    static double Talent(MatchEngine engine, Table t, string id)
    {
        var book = engine.Book;
        var d = book[id];
        double score = d.Priority;
        var hand = t.Hands[t.Side];
        if (d.Does("boost"))
        {
            double extra = hand.Where(c => book[c.Id].Musician)
                .Sum(c => engine.Actions.Cost(t, c) <= 2 ? .95 : .36);
            score += Math.Min(3, extra) - 2.4;
        }
        if (d.Does("choose"))
        {
            if (hand.Count >= book.Rules.HandLimit) score -= .7;
            if (hand.Count < 4) score++;
        }
        if (d.Does("gain") && hand.Count < 3) score += 1.5;
        if (d.Does("spin") && t.Hearts[t.Side] < t.Hearts[1 - t.Side]) score += .8;
        double payoff = t.Stage.Select(c => engine.Actions.Value(c) + c.Bonus * .4).DefaultIfEmpty(0).Max();
        if (d.Does("cash")) score += .6 * (payoff - 6);
        if (d.Does("echo")) score += .3 * (payoff - 4);
        if (d.Does("bounce") && hand.Count >= book.Rules.HandLimit) score -= 4;
        return score;
    }
}
