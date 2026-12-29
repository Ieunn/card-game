namespace Encore.Client;

public sealed record PracticeSettings(int StartingPlayer, string DefaultRival, string Autoplay,
    Dictionary<string, Rival> Rivals, string[] Sets, int Width, double Continuation, MulliganWeights Mulligan,
    PositionWeights Position, CardWeights Pick, TalentWeights Talent);

public sealed record Rival(int Trials, int Depth, double Noise, double Blend);
public sealed record MulliganWeights(int ExtraCost, int DuplicateCost);
public sealed record PositionWeights(double Win, double Opponent, double Threat, int Margin, double Beat,
    double Cost, double Exit, double Trigger, double Echo, double Stage, double Strongest, double Active,
    double LastBeat, double Blocked, double Card, int HandCap, double Less, double Bonus, double FreeBeats,
    double Growth, double Rebate);
public sealed record CardWeights(double Cost, double Affordable, double Echo, double Beats,
    double Score, double Growth, double Cash);
public sealed record TalentWeights(double Base, double Noise, int Cheap, double Light, double Heavy,
    double Cap, double Boost, double Full, int ChooseBelow, double Choose, int GainBelow, double Gain,
    double Spin, double Bonus, double Cash, double CashThreshold, double Echo, double EchoThreshold, double Bounce);
