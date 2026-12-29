namespace Encore.Rules;

public abstract record Move(string Kind)
{
    public sealed record Open(int[] Left, int[] Right) : Move("open");
    public sealed record Play(int Uid, int Target = 0, int? Slot = null) : Move("play");
    public sealed record Pick(string Id) : Move("pick");
    public sealed record Pass() : Move("pass");
    public static readonly Pass EndTurn = new();
}
