using System.Text.Json.Serialization;

namespace Encore.Rules;

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed record Effect
{
    public required string Op { get; init; }
    public string On { get; init; } = "sing";
    public string To { get; init; } = "";
    public string When { get; init; } = "";
    public string Per { get; init; } = "";
    public string From { get; init; } = "";
    public string? Pool { get; init; }
    public int? N { get; init; }
    public int? Flip { get; init; }
    public int? Price { get; init; }
    public int? MinCost { get; init; }
    public int? Less { get; init; }
}

public sealed record Definition
{
    public required int Cost { get; init; }
    public int? Value { get; init; }
    public string Genre { get; init; } = "";
    public string Target { get; init; } = "";
    public string[] Talents { get; init; } = [];
    public double Priority { get; init; } = 2;
    public required Effect[] Effects { get; init; }

    [JsonIgnore] public bool Musician => Value.HasValue;
    [JsonIgnore] public bool Positional => Effects.Any(e => e.To is "left" or "right" or "neighbors" or "ends");
    public bool Does(string op) => Effects.Any(e => e.Op == op);
    public bool Responds(string trigger) => Effects.Any(e => e.On == trigger);
}

public sealed record Band
{
    public required string Lead { get; init; }
    public required string[] Cards { get; init; }
    public string? Name { get; init; }
    public string? Cover { get; init; }
    public string? Preset { get; init; }
    public string? RemixOf { get; init; }
    public Dictionary<string, string>? Style { get; init; }
}

public sealed record Rival(int Trials, int Depth, double Noise, string[] Sets);

public sealed record Settings
{
    public required int Schema { get; init; }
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
    public required Dictionary<string, string> Genres { get; init; }
    public required Dictionary<string, Rival> Rivals { get; init; }
    public required string Autoplay { get; init; }
    public required string DefaultRival { get; init; }
    public required string DefaultSet { get; init; }
}
