using Encore.Rules;

namespace Encore.Shared;

public sealed record Band(string Lead, string[] Cards) : Deck(Lead, Cards)
{
    public string? Name { get; init; }
    public string? Cover { get; init; }
    public string? Preset { get; init; }
    public bool Edited { get; init; }
    public Dictionary<string, string>? Style { get; init; }
    public bool Matches(Deck other) => Lead == other.Lead && Cards.SequenceEqual(other.Cards);
}

public sealed record Pack(int Price, string Accent, string Type, Dictionary<string, string> Art);
public sealed record Shop(int Tickets, Dictionary<string, Pack> Packs);
