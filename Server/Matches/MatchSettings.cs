namespace Encore.Matches;

public sealed record MatchSettings(int MaxRooms, int QueueSeconds, int OpeningSeconds, int TurnSeconds,
    int ReconnectSeconds, int MatchSeconds, int ResultSeconds, int Strikes, int MoveLimit);
