using Encore.Rules;
using Encore.Shared;

internal sealed partial class RulesTests(Catalog catalog)
{
    readonly MatchEngine _engine = new(catalog.Book);
    readonly Band[] _bands = [catalog.Presets["rush"], catalog.Presets["curtain"]];
    RuleBook Book => _engine.Book;
    Settings Rules => Book.Rules;
    Actions Moves => _engine.Actions;
    Frame[] _frames = [];
    int _checks;

    public void Run()
    {
        Decks();
        Openings();
        StagePlay();
        Placement();
        Skills();
        Instruments();
        Records();
        Pocket();
        Chance();
        EveryCard();
        Seats();
        Extension();
        Tuning();
        Console.WriteLine($"PASS rules {_checks} checks, {Book.Cards.Count} cards");
    }

    void Expect(bool condition, string label)
    {
        if (!condition) throw new Exception($"Rules: {label}");
        _checks++;
    }

    Table Fresh(string[] stage, string[] hand, string lead = "summer", int seed = 125)
    {
        var t = Deal.New(Book, seed, _bands, 0);
        _engine.Submit(t, new Move.Open([], []));
        t.Stage.Clear();
        t.Hands = [[], []];
        t.Skills[0] = t.Leads[0] = lead;
        t.Beats = 12;
        foreach (var id in stage) Stage.Place(t, t.Make(id));
        foreach (var id in hand) t.Hands[0].Add(t.Make(id));
        return t;
    }

    void Go(Table t, Move move, MatchEngine? game = null)
    {
        game ??= _engine;
        var view = new Audience(game, _bands, 0);
        Expect(game.Submit(t, move, view.Capture), move.ToString());
        _frames = view.TakeFrames();
    }

    void Play(Table t, int src = 0, int target = -1, int? slot = null)
    {
        var card = src >= 0 ? t.Hands[t.Side][src] : t.Stage[-1 - src];
        Go(t, new Move.Play(card.Uid, target < 0 ? 0 : t.Stage[target].Uid, slot));
    }

    static bool Row(List<Piece> row, params string[] ids) => row.Select(c => c.Id).SequenceEqual(ids);
    Frame[] Events(string kind) => _frames.Where(e => e.Kind == kind).ToArray();

    void Decks()
    {
        foreach (var (key, set) in catalog.Presets)
            foreach (var lead in Rules.Leads.Keys)
                Expect(Book.ValidDeck(set with { Lead = lead }) == (set.Lead == lead), $"{key} with {lead}");
        var broken = _bands[0] with { Cards = Enumerable.Repeat("bird", Rules.DeckSize).ToArray() };
        Expect(!Book.ValidDeck(broken), "copy limit");
        Expect(!Book.ValidDeck(_bands[1] with { Cards = _bands[1].Cards[1..] }), "deck size");
        foreach (var lead in Rules.Leads.Keys)
            foreach (var pool in Enum.GetValues<Pool>())
                foreach (var id in Book.Candidates(lead, pool))
                    Expect(Book.Allowed(id, lead), $"candidate {pool} {lead} {id}");
    }

    void Openings()
    {
        foreach (int first in new[] { 0, 1 })
        {
            var t = Deal.New(Book, 813, _bands, first);
            Expect(t.Side == first && t.Stage.Count == Rules.StartStage, "starter");
            Expect(t.Stage.All(c => Book[c.Id].Genre == ""), "neutral openers");
            Expect(t.Hands.All(h => h.Count == Rules.Opening), "opening size");
            Move?[] invalid = [new Move.Play(0), Move.EndTurn, new Move.Open([1, 1], []),
                new Move.Open([-1], []), new Move.Open([], [99]), null];
            foreach (var move in invalid) Expect(!Moves.Legal(t, move), $"bad opening {move}");
            var replaced = t.Hands[0][1];
            var top = t.Decks[0][^1];
            Go(t, new Move.Open([1], []));
            Expect(t.Hands[0][1].Id == top && t.Hands[0][1].Uid != replaced.Uid, "draw before return");
            var remaining = t.Hands[0].Select(c => c.Id).Concat(t.Decks[0]);
            Expect(remaining.Order().SequenceEqual(t.Lists[0].Order()), "deck conservation");
            Expect(!_engine.Submit(t, new Move.Open([], [])), "already started");
            for (int j = 0; j < 14; j++)
            {
                int side = t.Side;
                Expect(t.Beats == Math.Min(Rules.Maximum, Rules.StartBeats[j % 2] + j / 2), "beat progression");
                if (j < 2) Expect(t.Hands[side].Count == Rules.Opening + Rules.BonusDraw[j] + Rules.Gifts[j].Length,
                    "opening bonus");
                if (t.Offers.Count > 0)
                {
                    Expect(t.Rounds[side] == Rules.SoloRound, "solo timing");
                    Go(t, new Move.Pick(t.Offers[0].Ids[0]));
                }
                if (j > 8) t.Hands[side].Clear();
                Go(t, Move.EndTurn);
                Expect(t.Side == 1 - side, "handoff");
            }
        }

        var stuck = Fresh([], []);
        foreach (var hand in stuck.Hands)
            foreach (var id in new[] { "curtain", "disco", "photo", "duo", "break", "riff", "blast", "headset" })
                hand.Add(stuck.Make(id));
        var before = Data.Encode(stuck.Hands);
        Go(stuck, Move.EndTurn);
        Expect(stuck.Stage.Count == Rules.ReopenSize && before.SequenceEqual(Data.Encode(stuck.Hands)), "no lost cards");
        stuck.Stage.Clear();
        stuck.Hands[0][0] = stuck.Make("soda");
        stuck.Hands[1][0] = stuck.Make("drum");
        Expect(Moves.Locked(stuck), "spare beats and steals cannot make a musician");
        stuck.Hands[0][0] = stuck.Make("bird");
        Expect(!Moves.Locked(stuck), "one musician prevents refill");
        stuck.Hands[0].RemoveAt(0);
        Expect(!Moves.Locked(stuck), "room to draw prevents refill");

        var table = Fresh([], ["bird"]);
        table.Decks[0].Clear();
        Play(table);
        Expect(table.Hands[0].Count == 0, "no free refill from draw");
        Go(table, Move.EndTurn);
        Go(table, Move.EndTurn);
        Expect(table.Hands[0].Count == Rules.Draw && table.Decks[0].Count == Rules.DeckSize - Rules.Draw,
            "refill between turns");
    }

    void Seats()
    {
        var table = Fresh(["duck", "gecko"], ["soda"]);
        table.Rebate.Singer = 1;
        var left = new Audience(_engine, _bands, 0).View(table);
        var right = new Audience(_engine, _bands, 1).View(table);
        var a = left.Board.Stage[0];
        var b = right.Board.Stage[0];
        Expect(a.Id == b.Id && a.Uid == b.Uid && a.Value == b.Value, "shared stage identity");
        Expect(a.Cost == Book["duck"].Cost - 1 && b.Cost == Book["duck"].Cost, "personal discount");
        Expect(left.Hints.Length > 0 && right.Hints.Length == 0, "active hints only");
        Expect(left.Board.OtherCount == right.Board.Hand.Length && left.Board.Hand.Length == right.Board.OtherCount,
            "private hands");

        var other = new Audience(_engine, _bands, 1);
        var light = Fresh(["peach"], ["flash", "host", "fox"]);
        int target = light.Stage[0].Uid;
        Expect(_engine.Submit(light, new Move.Play(light.Hands[0][0].Uid, target), other.Capture), "play stage boost");
        var effect = other.TakeFrames().Single(f => f.Kind == "boost");
        Expect(effect.Targets is [var shown] && shown == target, "other seat sees the public stage target");
        Expect(_engine.Submit(light, new Move.Play(light.Hands[0][0].Uid), other.Capture), "play hand boost");
        var hidden = other.TakeFrames().Single(f => f.Kind == "boost");
        Expect(hidden.Targets is [] && hidden.View!.Hand.Length == 0, "other seat cannot see private hand targets");
    }

    void Tuning()
    {
        var leads = Rules.Leads.ToDictionary();
        leads["summer"] = leads["summer"] with { NeedsSpace = false };
        var cards = Book.Cards.ToDictionary();
        cards["bird"] = cards["bird"] with { Lucky = 2 };
        cards["coin"] = cards["coin"] with { Effects = [new() { Op = "gain", Flip = 16 }] };
        var tuned = new MatchEngine(new RuleBook(Rules with { Leads = leads }, cards));

        var full = Fresh([], Enumerable.Repeat("fox", Rules.HandLimit).ToArray());
        Expect(!Moves.Legal(full, new Move.Play(0)) && tuned.Actions.Legal(full, new Move.Play(0)),
            "skill space requirement belongs to its definition");

        var t = Fresh(["bird"], ["coin", "coin"]);
        Go(t, new Move.Play(t.Hands[0][0].Uid), tuned);
        Expect(Events("coin").Count(c => c.Lucky == true) == 2, "passive ability follows the card and amount");
        Go(t, new Move.Play(t.Hands[0][0].Uid), tuned);
        Expect(!Events("coin").Any(c => c.Lucky == true), "passive budget is per turn");
        Go(t, Move.EndTurn, tuned);
        Expect(t.Lucky.Count == 0, "reset passive at the handoff");
    }

    void Extension()
    {
        var library = new EffectLibrary();
        library.Add("applause", (r, c, _, n, _) => r.Score(n * r.T.Stage.Count, c));
        var cards = Book.Cards.ToDictionary();
        cards["soda"] = cards["soda"] with { Effects = [new() { Op = "applause", N = 3 }] };
        var mode = new Catalog(Rules with { Goal = 6 }, cards, catalog.Presets, catalog.Shop, library);
        var special = new MatchEngine(mode.Book);
        var t = Fresh(["bird", "peach"], ["soda"]);
        var regular = t.Copy();
        Go(t, new Move.Play(t.Hands[0][0].Uid), special);
        Play(regular);
        Expect(t.Winner == 0 && t.Hearts[0] == 6 && regular.Hearts[0] == 0, "isolated effect and goal");
    }
}
