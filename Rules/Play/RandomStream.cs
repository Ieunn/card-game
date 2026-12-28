using System.Numerics;

namespace Encore.Rules;

// PCG32 with the stream and bounded sampling used for the original Godot 4.8 recordings.
public struct RandomStream
{
    const ulong Multiplier = 6364136223846793005UL;
    const ulong Increment = 2 * 1442695040888963407UL + 1;
    ulong _state;

    public long State
    {
        readonly get => unchecked((long)_state);
        set => _state = unchecked((ulong)value);
    }

    public static RandomStream Seeded(long seed) => new()
    {
        _state = unchecked((Increment + (ulong)seed) * Multiplier + Increment)
    };

    public uint Next()
    {
        var start = _state;
        _state = unchecked(Multiplier * start + Increment);
        uint word = (uint)(((start >> 18) ^ start) >> 27);
        return BitOperations.RotateRight(word, (int)(start >> 59));
    }

    public int Index(int count)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(count, 1);
        if (count == 1) return 0;
        uint size = (uint)count;
        uint threshold = unchecked(0u - size) % size;
        uint n;
        do n = Next(); while (n < threshold);
        return (int)(n % size);
    }

    public void Shuffle<T>(IList<T> items)
    {
        for (int i = items.Count - 1; i > 0; i--)
        {
            int j = Index(i + 1);
            (items[i], items[j]) = (items[j], items[i]);
        }
    }
}
