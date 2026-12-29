namespace Encore.Rules;

public sealed class Records(Resolution r)
{
    readonly HashSet<string> _playing = [];
    Table T => r.T;

    public void Play(Piece c, int target)
    {
        if (r.Exhausted) return;
        if (!r.Book[c.Id].Does("repeat")) T.Last = c.Id;
        r.Notify(Trigger.Record, c);
        r.Fire(c, Trigger.Sing, target);
    }

    public void SpinMany(int count, string id = "")
    {
        for (int i = 0; i < count; i++) Spin(id);
    }

    public void Spin(string id = "", int chosen = 0)
    {
        if (_playing.Count >= r.Book.Rules.SpinDepth || r.Exhausted) return;
        if (id != "")
        {
            TryTrack(id, chosen);
            return;
        }
        var tracks = r.Book.Candidates(T.Leads[T.Side], Pool.Spins).ToList();
        r.Dice.Shuffle(tracks);
        foreach (var track in tracks)
            if (TryTrack(track, chosen)) return;
    }

    bool TryTrack(string id, int chosen)
    {
        if (_playing.Contains(id) || r.Book[id].Does("repeat")) return false;
        var options = Actions.Options(T, r.Book[id].Target);
        if (options.Length == 0) return false;
        int uid = options.Contains(chosen) ? chosen : options[r.Dice.Next(options.Length)];
        var c = T.Make(id);
        r.Emit("spin", c, target: uid);
        _playing.Add(id);
        Play(c, uid);
        _playing.Remove(id);
        return true;
    }
}
