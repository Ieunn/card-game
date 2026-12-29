using System.Text.Json.Nodes;
using Encore.Client;
using Encore.Rules;
using Encore.Shared;

internal sealed partial class ClientTests(string root)
{
    readonly ClientContent _content = new(root, new Release("base"));
    int _checks;

    void Expect(bool ok, string label)
    {
        if (!ok) throw new Exception("Client: " + label);
        _checks++;
    }

    public async Task Run()
    {
        var temp = Directory.CreateTempSubdirectory("encore-tests-");
        try
        {
            var path = temp.FullName;
            Edit();
            Profile(path);
            await Practice();
            await Lesson(_content);
            await Content(path);
            Online(path);
            Console.WriteLine($"PASS client {_checks} checks");
        }
        finally
        {
            if (temp.Parent!.FullName == new DirectoryInfo(Path.GetTempPath()).FullName) temp.Delete(true);
        }
    }

    void Edit()
    {
        int saved = 0;
        var player = new Player(_content, save: _ => saved++);
        var bands = player.Collection;
        var text = player.Language;
        var draft = bands.Edit(0);
        var source = draft.Band;
        Expect(bands.Current.Preset == _content.Collection.DefaultSet, "selected preset");
        Expect(draft.Modify("star", true) == Change.Limit, "copy cap");
        string incoming = draft.Filter(Pool.Singer, "neutral", -1).Cards.First(id => !source.Cards.Contains(id));
        Expect(draft.Modify(incoming, true) == Change.Choose, "full hand requests replacement");
        Expect(draft.Modify("star", false, "star") == Change.Cancel, "same card cancels");
        Expect(draft.Modify("star", false, incoming) == Change.Replace && draft.Dirty, "replace");
        Expect(!bands.Current.Cards.Contains(incoming) && saved == 0, "draft isolated");
        Expect(draft.Commit("Custom", text) == 0 && saved == 1 && bands.Current.Name == "Custom", "single save");
        Expect(bands.Adopt(source) < 0 && saved == 1, "edited preset needs copy");
        draft.Reset();
        Expect(draft.Band.Matches(source), "restore template");
        draft.Compose(text, false);
        int added = draft.Commit(new string('a', 40), text);
        Expect(added > 0 && bands.Current.Name!.Length == _content.Collection.NameLimit, "copy, rename, limit");
        Expect(bands.Adopt(source) == added, "select exact match");
        bands.Lineup(added, 1, "ace");
        int count = bands.Bands.Count;
        bands.Remove(0);
        Expect(bands.Selected == added - 1 && bands.Opponent == 0 && bands.Bands.Count == count - 1, "reindex");
        bands.Remove(0);
        Expect(bands.Opponent == -1, "removed opponent");
        draft = bands.Edit(bands.Selected);
        int removed = draft.ExcludedBy("dj");
        draft.ChangeLead("dj");
        Expect(removed > 0 && draft.Band.Cards.Length == source.Cards.Length - removed, "genre filter");
        Expect(draft.Commit("Missing", text) == -1, "partial band rejected");
        draft.Compose(text, true);
        Expect(draft.Band.Cards.Length == 0 && draft.Band.Preset == null, "new band");
        foreach (var id in _content.Catalog.Presets["radio"].Cards)
            Expect(draft.Modify(id, true) == Change.Add, "build new band");
        Expect(draft.Commit("", text) >= 0 && bands.Current.Cover == bands.Current.Cards[0], "new cover");
        var all = draft.Filter(Pool.All, "", -1);
        foreach (var price in all.Prices)
            Expect(draft.Filter(Pool.All, "", price).Cards.All(c => _content.Catalog.Book[c].Cost == price), "price filter");
        Expect(player.Equip("night") && player.Wardrobe.Tickets == 6, "unlock");
        Expect(player.Equip("night") && player.Wardrobe.Tickets == 6 && player.Wardrobe.Worn.Count == 0, "take off");
        Expect(player.Equip("festival") && player.Equip("mint") && player.Wardrobe.Tickets == 0, "wear two categories");
        Expect(player.Equip("night") && player.Wardrobe.Worn["sleeve"] == "mint", "independent categories");
    }

    void Profile(string folder)
    {
        var path = Path.Combine(folder, "profile.json");
        Snapshot saved;
        using (var store = new ProfileStore(path))
        {
            var player = new Player(_content, save: store.Save);
            player.Graduate();
            player.Equip("night");
            player.NextLanguage();
            player.Collection.Lineup(2, 5, "ace");
            var match = new PracticeRoom(_content, player).Start(false, 7);
            Expect(match.Keep([1, 2]), "mulligan");
            saved = match.State;
            for (int i = 0; i < 10; i++) player.NextSpeed();
        }
        using var file = new ProfileStore(path);
        var restored = new Player(_content, file.Read(), file.Save);
        Expect(restored.Graduated && restored.Options is { Language: "en", Speed: 1 }, "flush last change on quit");
        Expect(restored.Wardrobe.Tickets == 6 && restored.Collection is { Selected: 2, Opponent: 5, Level: "ace" },
            "persistent choices");
        var room = new PracticeRoom(_content, restored);
        var resumed = room.Resume();
        Expect(Data.Encode(resumed.State).SequenceEqual(Data.Encode(saved)), "resume exact projected state");
        Expect(resumed.Play(Move.EndTurn), "handoff");
        resumed.TakeTurn();
        resumed.BeginThinking();
        resumed.Undo();
        Expect(Data.Encode(resumed.State).SequenceEqual(Data.Encode(saved)) && resumed.TakeTurn() == null,
            "undo drops background result");
        var demo = room.Start(true, 5);
        room.Repeat(demo);
        Expect(restored.Ongoing!.Pair.Seed == 7 && restored.NextFirst == 1, "demo preserves active practice");
    }

    async Task Practice()
    {
        var player = new Player(_content);
        var room = new PracticeRoom(_content, player);
        var game = new MatchEngine(_content.Catalog.Book);
        var coach = new Coach(game, _content.Practice, new Random(117));
        var local = room.Start(false, 17);
        var t = local.Checkpoint.Table;
        var before = Data.Encode(t);
        var sample = Coach.Sample(t);
        Expect(sample.Hands[1].Count == 0 && sample.Decks[1].Count == 0 && sample.Lists[1].Length == 0,
            "sample hides opponent");
        Expect(before.SequenceEqual(Data.Encode(t)), "sample isolation");
        Expect(local.Keep([]) && local.TakeTurn() != null, "start local");
        before = Data.Encode(t);
        foreach (var level in _content.Practice.Rivals.Keys)
            Expect(game.Actions.Legal(t, await coach.Plan(t, level)), $"valid plan {level}");
        Expect(before.SequenceEqual(Data.Encode(t)), "planner leaves live table unchanged");

        var match = room.Start(true, 91);
        for (int i = 0; i < 200 && match.State.Winner < 0; i++)
        {
            await NextBotTurn(match);
            Expect(!match.CanUndo && !match.Human, "demo has no player commands");
        }
        Expect(match.State.Winner >= 0 && player.Results.Count == 0, "autoplay finishes without profile writes");
    }

    static async Task NextBotTurn(LocalMatch local)
    {
        local.BeginThinking();
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(15));
        while (local.TakeTurn() == null) await Task.Delay(1, timeout.Token);
    }

    async Task Lesson(ClientContent content)
    {
        var player = new Player(content);
        var local = new PracticeRoom(content, player).Lesson();
        Expect(!local.Play(Move.EndTurn), "lesson requires the opening play");
        Expect(local.State.Board.Hand is [{ Id: "fox" }], "tutorial hand");
        Expect(local.Play(new Move.Play(local.State.Board.Hand[0].Uid)), "tutorial play");
        local.TakeTurn();
        Expect(local.Play(Move.EndTurn), "tutorial pass");
        local.TakeTurn();
        for (int i = 0; i < 4; i++) await NextBotTurn(local);
        Expect(local.Human && local.State.Board.Stage is [{ Id: "peach" }, { Id: "star" }], "tutorial script");
        Expect(local.Play(new Move.Play(local.State.Board.Hand[0].Uid, Slot: 1)), "tutorial insertion");
        local.TakeTurn();
        Expect(local.State.Winner == 0 && player.Graduated && player.Results.Count == 0, "tutorial graduation");
    }

    async Task Content(string folder)
    {
        var root = Path.Combine(folder, "change");
        var local = Path.Combine(root, "client");
        var shared = Path.Combine(root, "shared");
        foreach (var part in new[] { "shared", "client" })
        {
            Directory.CreateDirectory(Path.Combine(root, part));
            foreach (var file in Directory.GetFiles(Path.Combine(_content.Folder, part), "*.json"))
                File.Copy(file, Path.Combine(root, part, Path.GetFileName(file)));
        }

        void ChangeFile(string home, string name, Action<JsonNode> edit)
        {
            var path = Path.Combine(home, name + ".json");
            var doc = JsonNode.Parse(File.ReadAllBytes(path))!;
            edit(doc);
            File.WriteAllText(path, doc.ToJsonString());
        }

        var releases = new Releases(root);
        var existing = new Player(_content);
        existing.NextLanguage();
        existing.NextSpeed();
        existing.Equip("night");
        existing.Collection.Lineup(0, 1, "chill");
        new PracticeRoom(_content, existing).Start(false, 54);
        ChangeFile(shared, "shop", d => d["packs"]!["night"]!["price"] = 7);
        ChangeFile(local, "practice", d => d["rivals"]!.AsObject().Remove("chill"));
        ChangeFile(local, "display", d => d["genres"]!["pop"] = "#abcdef");
        ChangeFile(local, "collection", d => d["default_set"] = "late");
        var changed = releases.Open(null);
        Expect(changed.Catalog.Signature == _content.Catalog.Signature, "practice, display and default set are local");
        await Lesson(changed);
        ChangeFile(local, "display", d =>
        {
            d["languages"]!.AsArray().RemoveAt(1);
            d["speeds"] = new JsonArray(1);
            d["volume_steps"] = 5;
        });
        var smaller = releases.Open(null);
        var player = new Player(smaller, existing.Snapshot());
        Expect(player.Wardrobe.Tickets == 6 && new Player(smaller).Equip("night"), "no retroactive ticket charges");
        Expect(player.Options is { Language: "zh_CN", Speed: 0 }, "rebind display settings");
        player.ChangeVolume(true, -1);
        player.ChangeVolume(false, 2);
        Expect(player.Options is { Music: 0.4, Effects: 1 }, "volume controls follow display steps");
        var resumed = new PracticeRoom(smaller, player).Resume();
        Expect(player.Collection.Level == smaller.Practice.DefaultRival && resumed.Pair.Level == player.Collection.Level,
            "resume with the current practice roster");
        File.Copy(Path.Combine(_content.Folder, "client", "display.json"), Path.Combine(local, "display.json"), true);
        ChangeFile(shared, "show", d => d["goal"] = 87);
        Expect(releases.Open(null).Catalog.Signature != _content.Catalog.Signature, "goal affects online rules");
        ChangeFile(shared, "show", d => d["goal"] = 80);
        ChangeFile(shared, "cards", d =>
        {
            var cards = d.AsObject();
            var bird = cards["bird"];
            cards.Remove("bird");
            cards.Add("bird", bird);
        });
        Expect(releases.Open(null).Catalog.Signature != _content.Catalog.Signature, "pool order affects draws");
        ChangeFile(shared, "cards", d =>
        {
            d["koi"]!["lucky"] = 2;
            d["bird"]!["effects"]![0]!["n"] = 2;
            d["owl"]!["effects"]![0]!["n"] = 3;
            d["ticket"]!["effects"]![0]!["less"] = 2;
        });
        ChangeFile(shared, "show", d => d["leads"]!["sun"]!["effects"]![1]!["n"] = 2);
        ChangeFile(local, "zh_CN", d => d["card.bird"] = "喳喳");
        changed = releases.Open(null);
        var zh = changed.Languages["zh_CN"];
        var en = changed.Languages["en"];
        Expect(zh.Lines["koi"].Contains("两个反面") && en.Lines["koi"].Contains("2 tails"), "passive amounts");
        Expect(zh.Words["card.bird"] == "喳喳" && zh.Lines["bird"] == "抽两张牌。" && zh.Lines["ticket"].Contains("少花两拍"),
            "localized effect numbers");
        Expect(zh.Lines["sun"] == "收四颗心，抽两张牌。" && zh.Lines["owl"].EndsWith("唱三次。"), "multiple effects");
        Expect(en.Lines["owl"].EndsWith("sing 3 times.") && en.Lines["bird"] == "Draw 2 cards."
            && en.Lines["sun"].Contains("draw 2 cards"), "English plurals");
        ChangeFile(local, "en", d => d["act.bird"] = "Draw {missing}.");
        try { releases.Open(null); throw new Exception("Unresolved placeholder accepted"); }
        catch (InvalidDataException) { _checks++; }
    }
}
