using System.Text.Json.Serialization;

namespace Encore.Shared;

[JsonPolymorphic(TypeDiscriminatorPropertyName = "kind")]
[JsonDerivedType(typeof(Ready), "ready")]
[JsonDerivedType(typeof(Waiting), "waiting")]
[JsonDerivedType(typeof(Pong), "pong")]
[JsonDerivedType(typeof(Refusal), "error")]
[JsonDerivedType(typeof(Presence), "presence")]
[JsonDerivedType(typeof(StageMessage), "stage")]
public abstract record Response;
public sealed record Ready(string Reason = "") : Response;
public sealed record Waiting : Response;
public sealed record Pong : Response;
public sealed record Refusal(string Code) : Response;
public sealed record Presence(string Room, long AwayMs) : Response;
public sealed record StageMessage(string Room, int Rev, Snapshot State, long Clock, bool Held, string Cause,
    long AwayMs, string Move, Frame[] Frames, string Key, Band[]? Bands = null) : Response;
