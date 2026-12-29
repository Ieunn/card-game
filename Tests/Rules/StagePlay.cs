using Encore.Rules;
using Encore.Shared;

internal sealed partial class RulesTests
{
    void StagePlay()
    {
        var t = Fresh([], ["peach"]);
        Play(t);
        var musician = t.Stage[0];
        Expect(t.Hearts is [1, 0] && t.Hands[0].Count == 0, "arrive once");
        Go(t, Move.EndTurn);
        Play(t, -1);
        Expect(t.Hearts is [1, 4] && t.Stage.Count == 0, "other player claims farewell");
        Expect(!Moves.Legal(t, new Move.Play(musician.Uid)), "gone is gone");

        t = Fresh(["peach", "mochi", "bird", "star"], ["bird"]);
        Play(t);
        Expect(Row(t.Stage, "mochi", "bird", "star", "bird"), "fifth pushes oldest");
        Expect(t.Hearts[0] == 8, "exit, farewell, arrival, performance");

        // Isolate the interaction, including a real spin. The pool has exactly one record.
        var taxi = Book.Cards.Where(p => p.Value.Musician || p.Key == "taxi").ToDictionary();
        var revival = new MatchEngine(new RuleBook(Rules, taxi));
        foreach (int seed in new[] { 4, 8, 91 })
        {
            t = Fresh(["ray", "peach", "bird", "fox"], ["queen"], seed: seed);
            Go(t, new Move.Play(t.Hands[0][0].Uid, Slot: 1), revival);
            Expect(Events("spin").Any(e => e.Card?.Id == "taxi"), "revive record actually spun");
            Expect(Row(t.Stage, "bird", "queen", "fox", "ray") && t.Past is ["peach"],
                "paid placement survives a full-stage revival");
        }

        t = Fresh(["frog", "star", "mochi"], ["shark"]);
        Play(t);
        Expect(Row(t.Hands[0], "frog") && Row(t.Stage, "star", "mochi", "shark"), "ordered departure");
        t = Fresh(["star"], ["peach"]);
        Play(t, -1);
        Expect(t.Hearts[0] == Book["star"].Value, "no self-trigger");
        t = Fresh(["peach"], ["rex"]);
        Play(t);
        Expect(Row(t.Stage, "rex") && t.Hearts[0] == 14, "clear others");
        t = Fresh(["peach", "bat", "frog"], ["fuzz"]);
        t.Hearts[1] = 5;
        Play(t);
        Expect(t.Stage.Count == 4 && t.Hearts[0] == Book["fuzz"].Value + 5 && t.Hearts[1] == 3
            && Row(t.Hands[0], "frog"), "farewell without moving");
        t = Fresh(["bat"], []);
        t.Hearts[1] = 1;
        Play(t, -1);
        Expect(t.Hearts[1] == 0 && t.Hearts[0] == Book["bat"].Value + 1, "no negative totals");
    }

    void Placement()
    {
        var t = Fresh(["peach", "fox"], ["duck", "gecko", "shark"]);
        int uid = t.Hands[0][0].Uid;
        foreach (int slot in new[] { -1, 3, 9 })
            Expect(!Moves.Legal(t, new Move.Play(uid, Slot: slot)), "slot bounds");
        Expect(!Moves.Legal(t, new Move.Play(t.Stage[0].Uid, Slot: 0)), "cannot reposition shared call");
        Play(t, slot: 1);
        Expect(Row(t.Stage, "peach", "duck", "fox") && Events("encore").Length == 2, "both adjacent calls");
        int first = t.Stage[0].Uid;
        Play(t, slot: 0);
        Expect(t.Stage[1].Less == 1 && Stage.Oldest(t.Stage)!.Uid == first, "position and age differ");
        var preview = new Audience(_engine, _bands, 0).View(t);
        Expect(Row(t.Stage.Where(c => c.Uid != preview.Pushed).ToList(), "gecko", "duck", "fox")
            && t.Stage.Count == 4, "non-mutating projection");
        Play(t, slot: 1);
        Expect(Row(t.Stage, "gecko", "shark", "duck") && t.Past is ["peach", "fox"], "oldest leaves from right");
        t = Fresh(["peach", "bird"], ["switcheroo", "riff"]);
        first = t.Stage[0].Uid;
        Play(t);
        Expect(Row(t.Stage, "bird", "peach") && Stage.Oldest(t.Stage)!.Uid == first, "swap preserves age");
        Expect(!Moves.Legal(t, new Move.Play(t.Hands[0][0].Uid, first, 0)), "record has no slot");
        t = Fresh(["peach", "bird"], ["giraffe"], "sun");
        Play(t, slot: 1);
        Expect(Row(t.Stage, "giraffe", "bird") && t.Hands[0].Count == 1 && t.Hearts[0] == 7, "left exit, right echo");
        t = Fresh(["frog"], ["curtaincall"], "sun");
        Play(t, 0, 0);
        Expect(Row(t.Hands[0], "frog", "frog") && t.Stage.Count == 1, "double farewell");
        t = Fresh(["fox"], ["whale"], "dj");
        t.Last = "drum";
        t.Hearts[1] = 8;
        Play(t);
        Expect(Events("spin").Length == 2 && t.Hearts[1] == 8 - 2 * Book["drum"].Effects[0].N, "repeat twice");
        t = Fresh([], ["amp", "fever", "peach"], "snow");
        t.Decks[0] = ["dragon", "bird", "soda"];
        Play(t);
        Expect(t.Hands[0][^1] is { Id: "dragon", Less: 1 } && t.Decks[0] is ["bird", "soda"], "search and reduce");
        Play(t);
        Expect(t.Hands[0][0].Bonus == 0 && t.Hands[0][1].Bonus == Book["fever"].Effects[0].N, "buff printed cost");
    }
}
