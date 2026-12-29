using Encore.Rules;
using Encore.Shared;
using GArray = Godot.Collections.Array;
using Map = Godot.Collections.Dictionary;

namespace Encore.GodotHost;

// The hot path only writes visible values. No rules, JSON or table copies cross this bridge.
internal sealed class BoardView(Snapshot initial)
{
    readonly GArray _leads = ViewData.Strings(initial.Leads);
    readonly GArray _looks = new() { ViewData.Pairs(initial.Looks[0]), ViewData.Pairs(initial.Looks[1]) };

    static Map Card(Face face) => new()
    {
        ["id"] = face.Id, ["uid"] = face.Uid, ["cost"] = face.Cost, ["value"] = face.Value
    };

    static GArray Row(Face[] faces)
    {
        var row = new GArray();
        foreach (var face in faces) row.Add(Card(face));
        return row;
    }

    Map Layout(Board board) => new()
    {
        ["side"] = board.Side, ["turn"] = board.Turn, ["beats"] = board.Beats, ["allowance"] = board.Allowance,
        ["opening"] = board.Opening, ["played"] = board.Played, ["used"] = board.Used,
        ["hearts"] = ViewData.Numbers(board.Hearts), ["base"] = ViewData.Numbers(board.Base),
        ["remaining"] = ViewData.Numbers(board.Remaining), ["skills"] = ViewData.Strings(board.Skills),
        ["leads"] = _leads, ["looks"] = _looks, ["stage"] = Row(board.Stage), ["hand"] = Row(board.Hand),
        ["other_count"] = board.OtherCount
    };

    static string Message(Hint hint, bool used) => hint switch
    {
        { Targets.Length: > 0 } => "",
        { Uid: 0 } when used => "skill.used",
        { Missing: > 0 } => "need",
        { Need: Target.Pair or Target.Ends } => "need_pair",
        { Need: Target.History } => "unavailable",
        { Need: Target.Opposing } => "their_score",
        { Need: Target.Played } => "first_card",
        { Need: Target.Fullhand } => "fullhand",
        { Need: Target.Past } => "no.past",
        _ => "stage_empty"
    };

    public Map Position(Snapshot state)
    {
        var map = Layout(state.Board);
        var hints = new Map();
        foreach (var hint in state.Hints)
        {
            var targets = ViewData.Numbers(hint.Targets);
            targets.MakeReadOnly();
            hints[hint.Uid] = new Map
            {
                ["message"] = Message(hint, state.Board.Used), ["missing"] = hint.Missing ?? 0,
                ["targets"] = targets
            };
        }
        var offers = new GArray();
        foreach (var offer in state.Offers)
            offers.Add(new Map
            {
                ["talent"] = offer.Talent, ["ids"] = ViewData.Strings(offer.Ids), ["prices"] = ViewData.Numbers(offer.Prices)
            });
        map["winner"] = state.Winner;
        map["deck"] = ViewData.Strings(state.Deck);
        map["offers"] = offers;
        map["hints"] = hints;
        map["slots"] = state.Slots;
        map["pushed"] = state.Pushed;
        return map;
    }

    public GArray Events(Frame[] frames)
    {
        var output = new GArray();
        foreach (var f in frames)
        {
            var item = new Map
            {
                ["kind"] = f.Kind, ["side"] = f.Side, ["card"] = f.Card is { } face ? Card(face) : new Map()
            };
            if (f.View != null) item["view"] = Layout(f.View);
            if (f.Hearts != null) item["hearts"] = ViewData.Numbers(f.Hearts);
            if (f.N.HasValue) item["n"] = f.N.Value;
            if (f.Target.HasValue) item["target"] = f.Target.Value;
            if (f.Paid.HasValue) item["paid"] = f.Paid.Value;
            if (f.Steal.HasValue) item["steal"] = f.Steal.Value;
            if (f.Hit.HasValue) item["hit"] = f.Hit.Value;
            if (f.Hold.HasValue) item["hold"] = f.Hold.Value;
            if (f.Lucky.HasValue) item["lucky"] = f.Lucky.Value;
            if (f.Targets != null) item["targets"] = ViewData.Numbers(f.Targets);
            output.Add(item);
        }
        return output;
    }
}
