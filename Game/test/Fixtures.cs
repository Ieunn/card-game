using Encore.Client;
using Encore.Rules;
using Encore.Shared;
using Godot;

namespace Encore.GodotHost;

// Compiled only for editor tests. The production ports never expose a writable table.
public partial class Fixtures : RefCounted
{
    public static int Revision(NetworkPort port) => port.Link.Revision;

    static ClientContent Load(string path = "") => new(path == "" ? Concert.ContentPath() : path, new Release("base"));

    public static Godot.Collections.Dictionary Inspect(string path) => ViewData.Catalog(Load(path));

    public static MatchPort WithHand(string[] cards, string[] stage)
    {
        var content = Load();
        var player = new Player(content);
        var book = content.Catalog.Book;
        var pair = new Pairing(7, [player.Equipped(), player.Collection.Bands[1]], player.Collection.Level, 0);
        var table = Deal.New(book, pair.Seed, pair.Bands, 0);
        new MatchEngine(book).Submit(table, new Move.Open([], []));
        if (stage.Length > 0)
        {
            table.Stage.Clear();
            foreach (var id in stage) Stage.Place(table, table.Make(id));
        }
        table.Beats = 2;
        table.Hands[0] = cards.Select(id => table.Make(id)).ToList();
        var saved = player.Snapshot() with { Ongoing = new(pair, table) };
        return new MatchPort(new PracticeRoom(content, new Player(content, saved)).Resume());
    }

    public static PlayerPort WithResult(PlayerPort port, MatchPort match, bool online)
    {
        var content = Load();
        var data = port.Player.Snapshot();
        var view = match.Position;
        var summary = new Result(match.Session.State.Leads, view["hearts"].AsInt32Array(),
            view["winner"].AsInt32(), online);
        return new PlayerPort(new Player(content, data with { Results = [summary, .. data.Results] }), content);
    }
}
