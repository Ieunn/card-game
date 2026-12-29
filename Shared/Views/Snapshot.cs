using Encore.Rules;

namespace Encore.Shared;

public readonly record struct Face(string Id, int Uid, int Cost, int Value);
// Targets contains only legal plays. A failed prerequisite explains a disabled card.
public sealed record Hint(int Uid, int[] Targets, Target? Need = null, int? Missing = null);

// The table owner is the only producer of these detached, seat-relative values.
public sealed record Board(int Side, int Turn, int Beats, int Allowance, int Played, bool Used, bool Opening,
    int[] Hearts, int[] Base, string[] Skills, int[] Remaining, Face[] Stage, Face[] Hand, int OtherCount);

public sealed record Choice(string[] Ids, int[] Prices, bool Talent);

public sealed record Snapshot(Board Board, string[] Leads, Dictionary<string, string>[] Looks, int Winner,
    string[] Deck, Choice[] Offers, Hint[] Hints, int Slots, int Pushed);

public sealed record Frame(string Kind, int Side, Face? Card = null, Board? View = null, int[]? Hearts = null,
    int? N = null, int? Target = null, int? Paid = null, bool? Steal = null, bool? Hit = null, bool? Hold = null, bool? Lucky = null, int[]? Targets = null);
