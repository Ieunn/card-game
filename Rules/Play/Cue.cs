namespace Encore.Rules;

// Delivered synchronously so a listener can capture exactly the state of this event.
public readonly record struct Cue(string Kind, Piece? Card, int? N, int? Target, int? Paid,
    bool? Steal, bool? Hit, bool? Hold, bool? Lucky, int[]? Targets);

public delegate void Observe(Table table, in Cue cue);
