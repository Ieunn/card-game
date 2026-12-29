using System.Text.Json;
using Encore.Rules;
using Godot;
using Map = Godot.Collections.Dictionary;
using GArray = Godot.Collections.Array;

namespace Encore.Client;

public partial class RuleBridge : RefCounted
{
    MatchEngine _engine = null!;
    RuleBook Book => _engine.Book;
    Actions Actions => _engine.Actions;

    public string LoadRules(Map cards, Map show, Map presets)
    {
        try
        {
            _engine = new(new RuleBook(Values.Text(cards), Values.Text(show), Values.Text(presets)));
            return "";
        }
        catch (Exception e) when (e is InvalidDataException or JsonException) { return e.Message; }
    }

    public string Signature() => Book.Signature;
    public bool Allowed(string id, string lead) => Book.Allowed(id, lead);
    public GArray Candidates(string lead, string pool, int price) =>
        Values.Export(Book.Candidates(lead, pool, price)).AsGodotArray();

    public bool ValidBand(Map band) => Values.TryRead<Band>(band) is { } b && Book.ValidBand(b);

    public Map DealCards(int seed, GArray bands, int first) =>
        Values.Export(Deal.New(Book, seed, Values.Read<Band[]>(bands), first)).AsGodotDictionary();

    public Map View(Map table) =>
        Values.Export(Snapshot.Capture(Values.Read<Table>(table))).AsGodotDictionary();

    public Map Submit(Map table, Variant command, bool animate)
    {
        var t = Values.Read<Table>(table);
        var outcome = _engine.Submit(t, Parse(command), animate);
        if (outcome == null) return new();
        return new()
        {
            ["table"] = Values.Export(t),
            ["frames"] = Values.Export(outcome.Frames),
            ["steps"] = outcome.Steps
        };
    }

    static Move? Parse(Variant command)
    {
        if (command.VariantType != Variant.Type.Array) return null;
        using var doc = JsonDocument.Parse(Values.Text(command));
        return MoveCodec.Parse(doc.RootElement);
    }

    public bool Legal(Map table, Variant move) => Actions.Legal(Values.Read<Table>(table), Parse(move));
    public bool Locked(Map table) => Actions.Locked(Values.Read<Table>(table));
    public GArray Choices(Map table) => Values.Export(Actions.Choices(Values.Read<Table>(table))).AsGodotArray();
    public int Value(Map card) => Actions.Value(Values.Read<Piece>(card));
    public int Cost(Map table, Map card, int owner) =>
        Actions.Cost(Values.Read<Table>(table), Values.Read<Piece>(card), owner);
    public string Need(Map table, int uid) => Actions.Need(Values.Read<Table>(table), uid);
    public GArray Targets(Map table, string target) =>
        Values.Export(Actions.Options(Values.Read<Table>(table), target)).AsGodotArray();

    // One batch per rendered snapshot. The pointer never crosses the language boundary on mouse motion.
    public Map Preview(Map snapshot, int side)
    {
        var t = Values.Read<Table>(snapshot);
        var items = new Map();
        foreach (var c in t.Stage.Concat(t.Hands[side]))
        {
            if (c == null) continue;
            items[c.Uid] = Detail(c.Uid, Actions.Cost(t, c, side), Actions.Value(c));
        }
        items[0] = Detail(0, Book[t.Skills[side]].Cost, 0);
        int oldest = Stage.Oldest(t.Stage)?.Uid ?? -1;
        return new()
        {
            ["oldest"] = oldest,
            ["pieces"] = items,
            ["allowance"] = Actions.Allowance(t, t.Side),
            ["pushed"] = t.Stage.Count < Book.Rules.StageSize ? -1 : oldest,
            ["slots"] = Math.Min(t.Stage.Count + 1, Book.Rules.StageSize)
        };

        Map Detail(int uid, int cost, int value)
        {
            string goal = t.Side == side ? Actions.Need(t, uid) : "invalid";
            return new()
            {
                ["cost"] = cost,
                ["value"] = value,
                ["goal"] = goal,
                ["targets"] = Values.Export(Actions.Options(t, goal))
            };
        }
    }

    public GArray Mulligan(Map table, int side) =>
        Values.Export(new Coach(_engine).Mulligan(Values.Read<Table>(table), side)).AsGodotArray();

    public GArray Plan(Map table, string level)
    {
        var move = new Coach(_engine).Choose(Values.Read<Table>(table), level);
        return move == null ? new() : Values.Export(move).AsGodotArray();
    }
}
