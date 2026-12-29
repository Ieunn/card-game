using Encore.Rules;

namespace Encore.Shared;

// Board order stays left to right. Seat 0 is always the viewer, except in local autoplay
// where the viewer follows the active hand and both score positions stay fixed.
public sealed class Audience(MatchEngine game, Band[] bands, int seat, bool follow = false)
{
    readonly string[] _leads = [bands[seat].Lead, bands[1 - seat].Lead];
    readonly Dictionary<string, string>[] _looks = [bands[seat].Style ?? [], bands[1 - seat].Style ?? []];
    readonly List<Frame> _frames = [];
    Actions Actions => game.Actions;

    T[] Pair<T>(T[] pair) => [pair[seat], pair[1 - seat]];
    int Viewer(Table t) => follow ? t.Side : seat;
    Face FaceOf(Table t, Piece c) => new(c.Id, c.Uid, Actions.Cost(t, c, Viewer(t)), Actions.Value(c));

    Face[] Row(Table t, List<Piece> pieces)
    {
        var row = new Face[pieces.Count];
        for (int i = 0; i < row.Length; i++) row[i] = FaceOf(t, pieces[i]);
        return row;
    }

    Board BoardOf(Table t) => new(t.Side ^ seat, t.Turn, t.Beats, Actions.Allowance(t, t.Side), t.Played,
        t.Used, t.Opening, Pair(t.Hearts), Pair(t.Base), Pair(t.Skills),
        [t.Decks[seat].Count, t.Decks[1 - seat].Count], Row(t, t.Stage), Row(t, t.Hands[Viewer(t)]),
        t.Hands[1 - Viewer(t)].Count);

    public Snapshot View(Table t)
    {
        var board = BoardOf(t);
        bool active = Viewer(t) == t.Side;
        int size = game.Book.Rules.StageSize;
        return new(board, _leads, _looks, t.Winner < 0 ? -1 : t.Winner ^ seat,
            t.Decks[Viewer(t)].Order(StringComparer.Ordinal).ToArray(), active ? Choices(t.Offers) : [],
            active && !follow && !t.Opening && t.Winner < 0 && t.Offers.Count == 0 ? Hints(t, board) : [],
            Math.Min(t.Stage.Count + 1, size), t.Stage.Count < size ? -1 : Stage.Oldest(t.Stage)!.Uid);
    }

    Choice[] Choices(List<Offer> offers)
    {
        if (offers.Count == 0) return [];
        var result = new Choice[offers.Count];
        for (int i = 0; i < result.Length; i++)
        {
            var offer = offers[i];
            var costs = Array.ConvertAll(offer.Ids, id => game.Book[id].Price(offer.Less));
            result[i] = new(offer.Ids, costs, offer.Talent);
        }
        return result;
    }

    Hint[] Hints(Table t, Board board)
    {
        Hint HintFor(int uid, int cost)
        {
            if (cost > t.Beats) return new(uid, [], Missing: cost - t.Beats);
            var goal = Actions.Need(t, uid);
            var targets = Actions.Options(t, goal);
            return targets.IsEmpty ? new(uid, [], goal) : new(uid, targets.ToArray());
        }

        var hints = new Hint[board.Stage.Length + board.Hand.Length + 1];
        int i = 0;
        hints[i++] = t.Used ? new(0, []) : HintFor(0, game.Book[t.Skills[t.Side]].Cost);
        foreach (var card in board.Stage) hints[i++] = HintFor(card.Uid, card.Cost);
        foreach (var card in board.Hand) hints[i++] = HintFor(card.Uid, card.Cost);
        return hints;
    }

    public void Capture(Table t, in Cue cue)
    {
        bool own = t.Side == Viewer(t);
        var card = cue.Card;
        bool visible = card != null && (own || !t.Hands[t.Side].Contains(card));
        var targets = cue.Targets;
        if (!own && targets != null) targets = PublicTargets(t.Stage, targets);
        // Score and coin cues do not reposition any cards.
        _frames.Add(new(cue.Kind, t.Side ^ seat, visible ? FaceOf(t, card!) : null,
            cue.Kind is "score" or "coin" ? null : BoardOf(t), cue.Kind == "score" ? Pair(t.Hearts) : null,
            cue.N, cue.Target, cue.Paid, cue.Steal, cue.Hit, cue.Hold, cue.Lucky, targets));
    }

    static int[] PublicTargets(List<Piece> stage, int[] targets) =>
        targets.Where(uid => stage.Any(member => member.Uid == uid)).ToArray();

    public Frame[] TakeFrames()
    {
        var result = _frames.ToArray();
        _frames.Clear();
        return result;
    }
}
