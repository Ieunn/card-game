namespace Encore.Rules;

public record Deck(string Lead, string[] Cards);

public sealed record Settings
{
    public required int DeckSize { get; init; }
    public required int Copies { get; init; }
    public required int StageSize { get; init; }
    public required int StartStage { get; init; }
    public required int Opening { get; init; }
    public required int HandLimit { get; init; }
    public required int Draw { get; init; }
    public required int Goal { get; init; }
    public required int Maximum { get; init; }
    public required int EffectsLimit { get; init; }
    public required int SoloRound { get; init; }
    public required int[] StartBeats { get; init; }
    public required int[] BonusDraw { get; init; }
    public required string[][] Gifts { get; init; }
    public required Dictionary<string, Definition> Leads { get; init; }
    public required Dictionary<string, Definition> Talents { get; init; }
    public required int ReopenSize { get; init; }
    public required int SpinDepth { get; init; }
}
