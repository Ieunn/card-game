namespace Encore.Rules;

public sealed record Outcome(IReadOnlyList<Frame> Frames, int Steps, bool Random);

public sealed class MatchEngine(RuleBook book)
{
    public RuleBook Book { get; } = book;
    public Actions Actions { get; } = new(book);

    public Outcome? Submit(Table t, Move? move, bool animate = false)
    {
        if (!Actions.Legal(t, move)) return null;
        var r = new Resolution(this, t, animate);
        switch (move)
        {
            case Move.Open open: r.Hands.Open(open); StartTurn(r); r.Emit("open"); break;
            case Move.Pass: EndTurn(r); StartTurn(r); break;
            case Move.Pick pick: AcceptOffer(r, pick.Id); break;
            case Move.Play play: Play(r, play); break;
        }
        if (t.Hearts[t.Side] >= Book.Rules.Goal)
        {
            t.Winner = t.Side;
            t.Offers.Clear();
        }
        t.Rng = r.Dice.State;
        return new(r.Frames, r.Steps, r.Random);
    }

    void StartTurn(Resolution r)
    {
        var t = r.T;
        int a = t.Side;
        var s = Book.Rules;
        t.Rounds[a]++;
        t.Played = 0;
        t.Used = false;
        t.Lucky.Clear();
        t.Beats = Actions.Allowance(t, a);
        t.Base = [.. t.Hearts];
        if (t.Turn > 0) r.Emit("change");
        if (t.Rounds[a] > 1) r.Hands.Draw(s.Draw, refill: true);
        else
        {
            foreach (var gift in s.Gifts[t.Turn % 2]) r.Hands.Give(gift);
            r.Hands.Draw(s.BonusDraw[t.Turn % 2], refill: true);
        }
        if (t.Rounds[a] == s.SoloRound)
        {
            t.Offers.Add(new(t.Leads[a], s.Leads[t.Leads[a]].Talents, 0, "talent"));
            t.OfferLess = 0;
        }
        if (Actions.Locked(t))
        {
            Deal.FillStage(Book, t, ref r.Dice, 2);
            r.Emit("reopen");
        }
    }

    static void EndTurn(Resolution r)
    {
        var t = r.T;
        int a = t.Side;
        foreach (var c in t.Hands[a].ToArray()) r.Fire(c, "held");
        t.Previous = t.Hearts[a] - t.Base[a];
        t.Peak[a] = Math.Max(t.Peak[a], t.Previous);
        t.Turn++;
        (t.Rebate, t.Reserved) = (t.Reserved, t.Rebate);
        t.Side = 1 - a;
    }

    static void AcceptOffer(Resolution r, string id)
    {
        var t = r.T;
        var offer = t.Offers[0];
        t.Offers.RemoveAt(0);
        if (offer.Kind == "talent")
        {
            t.Skills[t.Side] = id;
            r.Emit("talent", new(id, 0));
        }
        else r.Hands.Give(id, offer.Less);
        if (t.Offers.Count > 0) t.OfferLess = t.Offers[0].Less;
    }

    void Play(Resolution r, Move.Play action)
    {
        var t = r.T;
        if (action.Uid == 0)
        {
            var lead = new Piece(t.Skills[t.Side], 0);
            t.Used = true;
            t.Beats -= Book[lead.Id].Cost;
            r.Emit("skill", lead, target: action.Target);
            r.Fire(lead, "sing", action.Target);
            return;
        }
        var card = t.Find(action.Uid)!;
        int paid = Actions.Cost(t, card);
        bool musician = Book[card.Id].Musician;
        t.Beats -= paid;
        t.Rebate.Consume(musician);
        t.Played++;
        if (t.Stage.Contains(card))
        {
            r.Band.Sing(card, again: true);
            r.Band.Leave(card);
            return;
        }
        t.Hands[t.Side].Remove(card);
        r.Emit("play", card, target: action.Target, paid: paid);
        if (musician) r.Band.Join(card, action.Slot);
        else r.Records.Play(card, action.Target);
    }
}
