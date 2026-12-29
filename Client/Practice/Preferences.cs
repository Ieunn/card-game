using Encore.Rules;

namespace Encore.Client;

internal sealed class Preferences(MatchEngine engine, PracticeSettings settings, Random dice)
{
    readonly RuleBook _book = engine.Book;

    public double Estimate(Table t, bool ending)
    {
        var w = settings.Position;
        int side = t.Side;
        if (t.Winner == side) return _book.Rules.Goal + w.Win;
        int theirs = t.Hearts[1 - side];
        double score = t.Hearts[side] - w.Opponent * theirs - w.Threat * Math.Max(0, theirs + w.Margin - _book.Rules.Goal);
        int beats = ending ? 0 : t.Beats;
        score += beats * w.Beat;
        double gifted = 0, best = 0;
        foreach (var c in t.Stage)
        {
            var d = _book[c.Id];
            double extra = d.Value!.Value + c.Bonus - d.Cost * w.Cost;
            if (d.Responds(Trigger.Exit)) extra += w.Exit;
            if (d.Responds(Trigger.Record) || d.Responds(Trigger.Arrival) || d.Responds(Trigger.Farewell)) extra += w.Trigger;
            if (d.Does("echo") && t.Stage.Count > 1) extra += w.Echo;
            gifted += Math.Max(0, extra);
            best = Math.Max(best, extra);
        }
        score -= (w.Stage * gifted + w.Strongest * best) * (beats > 1 ? w.Active : beats == 1 ? w.LastBeat : 1);
        var hand = t.Hands[side];
        if (t.Stage.Count == 0 && hand.Count == _book.Rules.HandLimit && hand.Any(c => _book[c.Id].Musician))
            score -= w.Blocked;
        score += w.Card * Math.Min(w.HandCap, hand.Count);
        foreach (var c in hand)
        {
            score += c.Less * w.Less + c.Bonus * w.Bonus;
            var d = _book[c.Id];
            if (d.Does("beats") && d.Cost == 0) score += w.FreeBeats;
            if (d.Does("grow")) score += w.Growth;
        }
        return score + w.Rebate * (t.Rebate.Singer + t.Rebate.Record);
    }

    public Move.Pick Pick(Table t)
    {
        var offer = t.Offers[0];
        return new(offer.Ids.MaxBy(id => offer.Talent
            ? Talent(t, id) + dice.NextDouble() * settings.Talent.Noise
            : Card(_book[id], offer.Less, t))!);
    }

    double Card(Definition d, int discount, Table t)
    {
        int cost = d.Price(discount);
        var w = settings.Pick;
        double score = (d.Value ?? 1) - cost * w.Cost;
        if (cost <= t.Beats) score += w.Affordable;
        if (d.Does("echo") && t.Stage.Count > 0) score += w.Echo;
        if (d.Does("beats")) score += w.Beats;
        if (d.Does("gain") || d.Does("steal")) score += w.Score;
        if (d.Does("grow") || d.Does("cut")) score += w.Growth;
        if (d.Does("cash") && t.Stage.Count > 0) score += w.Cash;
        return score;
    }

    double Talent(Table t, string id)
    {
        var w = settings.Talent;
        var d = _book[id];
        double score = w.Base;
        var hand = t.Hands[t.Side];
        if (d.Does("boost"))
        {
            double extra = hand.Where(c => _book[c.Id].Musician)
                .Sum(c => engine.Actions.Cost(t, c) <= w.Cheap ? w.Light : w.Heavy);
            score += Math.Min(w.Cap, extra) - w.Boost;
        }
        if (d.Does("choose"))
        {
            if (hand.Count >= _book.Rules.HandLimit) score -= w.Full;
            if (hand.Count < w.ChooseBelow) score += w.Choose;
        }
        if (d.Does("gain") && hand.Count < w.GainBelow) score += w.Gain;
        if (d.Does("spin") && t.Hearts[t.Side] < t.Hearts[1 - t.Side]) score += w.Spin;
        double payoff = t.Stage.Select(c => engine.Actions.Value(c) + c.Bonus * w.Bonus).DefaultIfEmpty(0).Max();
        if (d.Does("cash")) score += w.Cash * (payoff - w.CashThreshold);
        if (d.Does("echo")) score += w.Echo * (payoff - w.EchoThreshold);
        if (d.Does("bounce") && hand.Count >= _book.Rules.HandLimit) score -= w.Bounce;
        return score;
    }
}
