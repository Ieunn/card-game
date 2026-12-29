using System.Text.Json.Serialization;
using Encore.Rules;

namespace Encore.Shared;

[JsonPolymorphic(TypeDiscriminatorPropertyName = "kind")]
[JsonDerivedType(typeof(Hello), "hello")]
[JsonDerivedType(typeof(Pulse), "pulse")]
[JsonDerivedType(typeof(Enqueue), "queue")]
[JsonDerivedType(typeof(Cancel), "cancel")]
[JsonDerivedType(typeof(Leave), "leave")]
[JsonDerivedType(typeof(Sync), "sync")]
[JsonDerivedType(typeof(Resign), "resign")]
[JsonDerivedType(typeof(Redraw), "redraw")]
[JsonDerivedType(typeof(Play), "play")]
[JsonDerivedType(typeof(Pick), "pick")]
[JsonDerivedType(typeof(Pass), "pass")]
public abstract record Request;
public sealed record Hello(string Build, string Provider, string Proof, string? Resume = null) : Request;
public sealed record Pulse : Request;
public sealed record Enqueue(Deck Deck, Dictionary<string, string> Style) : Request;
public sealed record Cancel : Request;
public sealed record Leave : Request;
public abstract record AtTable(string Room) : Request;
public sealed record Sync(string Room) : AtTable(Room);
public sealed record Resign(string Room) : AtTable(Room);
public abstract record ActionRequest(string Room, int Rev) : AtTable(Room);
public sealed record Redraw(string Room, int Rev, int[] Indices) : ActionRequest(Room, Rev);
public sealed record Play(string Room, int Rev, int Uid, int Target, int? Slot = null) : ActionRequest(Room, Rev);
public sealed record Pick(string Room, int Rev, string Id) : ActionRequest(Room, Rev);
public sealed record Pass(string Room, int Rev) : ActionRequest(Room, Rev);
