using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

public enum MatchMode { Play, Demo, Lesson, Online }
public sealed record Turn(string Move, Frame[] Frames);

// Presentation reads the current seat, submits an intent and consumes one settled turn at a time.
public interface IMatch
{
    MatchMode Mode { get; }
    Snapshot State { get; }
    Band[]? Bands { get; }
    bool Human { get; }
    bool Keep(int[] indices);
    bool Play(Move action);
    Turn? TakeTurn();
}
