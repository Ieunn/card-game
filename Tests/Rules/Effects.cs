using Encore.Rules;
using Encore.Shared;

internal sealed partial class RulesTests
{
    void Skills()
    {
        foreach (var (lead, definition) in Rules.Leads)
        {
            var t = Fresh(["peach"], [], lead);
            t.Hearts[1] = 3;
            var skill = new Move.Play(0, lead == "dj" ? t.Stage[0].Uid : 0);
            Go(t, skill);
            Expect(!Moves.Legal(t, skill) && t.Used && t.Played == 0, "one use, not a card");
            Expect(lead switch
            {
                "summer" => t.Offers[0].Ids.Length == 2,
                "sun" => t.Hearts[0] == 4 && t.Hands[0].Count == 1,
                "snow" => t.Hearts is [2, 1],
                "dj" => Row(t.Hands[0], "peach") && t.Hearts[0] == 0 && t.Hands[0][0].Less == 1,
                _ => false
            }, $"skill {lead}");

            t = Fresh(["peach"], [], lead);
            t.Side = 1;
            t.Turn = 2 * Rules.SoloRound - 3;
            t.Rounds[0] = Rules.SoloRound - 1;
            t.Hearts[1] = 10;
            Go(t, Move.EndTurn);
            Expect(t.Offers.Count == 1 && t.Offers[0].Ids.SequenceEqual(definition.Talents) && t.Skills[0] == lead,
                "matching talents");
            Expect(!Moves.Legal(t, new Move.Pick(lead)) && !Moves.Legal(t, Move.EndTurn), "talent eligibility");
            foreach (var option in definition.Talents)
            {
                var trial = t.Copy();
                Go(trial, new Move.Pick(option));
                Expect(trial.Skills[0] == option && trial.Leads[0] == lead && !trial.Used, "talent leaves lead");
                int beats = trial.Beats;
                var activate = new Move.Play(0, Actions.Options(trial, Moves.Need(trial, 0))[0]);
                Go(trial, activate);
                Expect(trial.Beats == beats - Book[option].Cost && trial.Used, "pay new cost");
                foreach (var offer in trial.Offers)
                    foreach (var id in offer.Ids) Expect(Book.Allowed(id, lead), "original genre");
                Expect(!Moves.Legal(trial, activate), "talent once");
            }
        }
        foreach (var lead in new[] { "summer", "dj" })
        {
            var t = Fresh(["fox"], [], lead);
            while (t.Hands[0].Count < Rules.HandLimit) t.Hands[0].Add(t.Make("bird"));
            Expect(!Moves.Legal(t, new Move.Play(0, lead == "dj" ? t.Stage[0].Uid : 0)), "no disappearing recruit");
        }
    }

    void Instruments()
    {
        var t = Fresh([], ["fox", "soda", "cherry", "call"]);
        for (int i = 0; i < 4; i++) Play(t);
        Expect(t.Played == 4 && t.Hearts[0] == 15, "opening / third card / previous plays");
        t = Fresh(["duck", "bird", "peach"], ["duo"]);
        Play(t, 0, 0);
        Expect(t.Hands[0].Count == 2 && t.Hearts[0] == 4 && t.Stage.Count == 3, "neighbor sings twice");
        t = Fresh(["duck", "duck", "raven", "duck"], ["disco"]);
        Play(t);
        Expect(Events("encore").Length < Rules.EffectsLimit && t.Hearts[0] > 8, "echoes stop at active ancestor");
        t = Fresh(["peach", "peach", "peach"], ["prism"]);
        Play(t);
        Expect(t.Hearts[0] == 13, "full stage");
        t = Fresh([], ["queen"]);
        Play(t);
        Expect(t.Hearts[0] == 22, "solo");
        t = Fresh(["fox"], ["twin"]);
        Play(t);
        Expect(t.Hearts[0] == 6, "pair");
        t = Fresh([], ["bubble"]);
        t.Hearts[1] = 1;
        Play(t);
        Expect(t.Hearts[0] == Book["bubble"].Value + Book["bubble"].Effects[0].N, "behind at start");
        t = Fresh([], ["howl"]);
        t.Decks[0] = ["bird", "break", "fox", "riff"];
        Play(t);
        Expect(Row(t.Stage, "howl", "fox", "bird") && t.Decks[0] is ["break"] && Row(t.Hands[0], "riff"),
            "fetch in deck order, resolve on entry");
    }

    void Records()
    {
        var t = Fresh(["peach", "frog"], ["riff", "loop", "curtain"]);
        Expect(!Moves.Legal(t, new Move.Play(t.Hands[0][1].Uid)), "no previous record");
        Play(t, 0, 0);
        Expect(t.Hearts[0] == 1 && t.Stage.Count == 2, "echo keeps musician");
        Expect(!Moves.Legal(t, new Move.Play(t.Hands[0][0].Uid)), "replay needs target");
        Play(t, 0, 1);
        Expect(Events("encore")[0].Card?.Id == "frog" && t.Last == "riff", "loop chooses target");
        Play(t, 0, 0);
        Expect(t.Hearts[0] == 6 && Row(t.Stage, "frog"), "cash and farewell");
        t = Fresh(["peach", "bird", "duck"], ["duo"]);
        Expect(!Moves.Legal(t, new Move.Play(t.Hands[0][0].Uid, t.Stage[^1].Uid)), "pair needs right neighbor");
        t = Fresh(["bandit"], ["soda", "blast"]);
        Play(t);
        Play(t);
        Expect(t.Hearts[0] == 6, "each record");
        t = Fresh(["peach", "mochi", "frog"], ["break"]);
        Play(t);
        Expect(t.Hearts[0] == 11 && Row(t.Hands[0], "frog") && t.Stage.Count == 0, "ordered finale");
        t = Fresh(["nap"], ["photo", "headset"]);
        t.Stage[0].Bonus = 5;
        Play(t, 0, 0);
        Play(t, 0, 0);
        Expect(t.Hands[0][0].Uid != t.Hands[0][1].Uid && t.Hands[0].All(c => c.Bonus == 5), "copy identity and value");
        Expect(t.Stage.Count == 0 && t.Past.Count == 0 && t.Hands[0][1].Less == 2, "bounce skips departure");
        t = Fresh(["mix", "bird"], ["disco"]);
        while (t.Hands[0].Count < Rules.HandLimit) t.Hands[0].Add(t.Make("fox"));
        Play(t);
        Expect(t.Offers.Count == 1 && t.Hands[0].Count == Rules.HandLimit - 1, "discovery reserves last slot");
        var pick = t.Offers[0].Ids[0];
        Expect(!Moves.Legal(t, Move.EndTurn) && !Moves.Legal(t, new Move.Pick("queen")), "mandatory choice");
        Go(t, new Move.Pick(pick));
        Expect(t.Hands[0][^1].Id == pick && t.Offers.Count == 0, "chosen card kept");
    }

    void Pocket()
    {
        var t = Fresh(["peach"], ["punk", "host", "nap", "soda"]);
        t.Hands[1].Add(t.Make("punk"));
        Play(t, 1);
        Expect(t.Hands[0] is [{ Bonus: 1 }, { Bonus: 1 }, { Bonus: 0 }], "musicians in hand grow");
        Play(t, -1);
        Expect(t.Hands[0][0].Less == 1 && t.Hands[1][0].Less == 0, "actor discount");
        Go(t, Move.EndTurn);
        Expect(t.Hands[0][1].Bonus == 3, "waiting stacks");
        t = Fresh([], ["jazz", "seal", "riff"]);
        Play(t);
        Expect(Moves.Cost(t, t.Hands[0][0]) == 0, "immediate reduction");
        Go(t, Move.EndTurn);
        Expect(t.Rebate.Singer == 0 && t.Reserved.Singer == 2, "private discount");
        Go(t, Move.EndTurn);
        Play(t);
        Expect(t.Rebate.Singer == 0 && t.Rebate.Record == 1, "one use per category");
        Go(t, Move.EndTurn);
        Go(t, Move.EndTurn);
        Expect(Moves.Cost(t, t.Hands[0][0]) == 1, "record discount lasts");
        int cost = t.Beats;
        Play(t, 0, 1);
        Expect(t.Beats == cost - 1 && t.Rebate.Record == 1, "echo reapplies discount");
    }

    void Chance()
    {
        int hits = 0, misses = 0, turned = 0;
        for (int n = 0; n < 48; n++)
        {
            var t = Fresh(["koi", "ham"], ["coin"], "sun", 1133 + n);
            Play(t);
            var coins = Events("coin");
            int count = coins.Count(c => c.Hit == true);
            int saved = coins.Count(c => c.Lucky == true);
            hits += count;
            misses += coins.Length - count;
            turned += saved;
            Expect(saved <= 1 && saved + 3 == coins.Length, "one conversion instead of a fourth flip");
            Expect(t.Hearts[0] == 6 + 2 * count, "coin trigger once");
        }
        Expect(hits > 0 && misses > 0 && turned > 0, "varied flips");
        for (int n = 0; n < 24; n++)
        {
            var t = Fresh(["bandit", "otter"], ["lion"], "snow", 271 + n);
            Play(t);
            Expect(Events("spin").Length >= 3, "random record chain");
        }
    }

    void EveryCard()
    {
        var expanded = new MatchEngine(new RuleBook(Rules with { EffectsLimit = 2 * Rules.EffectsLimit }, Book.Cards));
        foreach (var id in Book.Cards.Keys)
        {
            var t = Fresh(["bird", "peach", "star"], [id]);
            t.Last = "photo";
            t.Played = 1;
            t.Past.Add("bird");
            t.Hearts[1] = 2;
            int uid = t.Hands[0][0].Uid;
            var m = new Move.Play(uid, Actions.Options(t, Moves.Need(t, uid))[0]);
            Expect(Moves.Choices(t).Contains(m), "reachable " + id);
            var control = t.Copy();
            Go(t, m);
            expanded.Submit(control, m);
            Expect(Data.Encode(control).SequenceEqual(Data.Encode(t)), "effect budget " + id);
            Expect(_frames[0].View is { Stage.Length: 3, Hand.Length: 0 }, "independent frame " + id);
            foreach (var action in Moves.Choices(t)) Expect(Moves.Legal(t, action), "legal enumeration " + id);
        }
        var last = Fresh(["fox"], ["fox", "fox", "break"]);
        last.Beats = 0;
        Move?[] invalid = [null, new Move.Play(0), new Move.Play(last.Hands[0][0].Uid), new Move.Pick("peach")];
        foreach (var m in invalid) Expect(!Moves.Legal(last, m), "invalid play");
        last.Beats = 12;
        Expect(Moves.Legal(last, new Move.Play(last.Hands[0][1].Uid)), "second copy selectable");
        last.Hearts[0] = Rules.Goal - 1;
        Play(last);
        Expect(last.Winner == 0 && Moves.Choices(last).Count == 0 && !Moves.Legal(last, Move.EndTurn), "win on card");
    }
}
