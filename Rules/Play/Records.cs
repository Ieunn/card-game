namespace Encore.Rules;

internal sealed class Records(Resolution r)
{
    readonly HashSet<string> _playing = [];
    Table T => r.T;

    public void Play(Piece c, int target)
    {
        if (r.Exhausted) return;
        if (!r.Book[c.Id].Does("repeat")) T.Last = c.Id;
        r.Notify("record", c);
        r.Fire(c, "sing", target);
    }

    public void Spin(string id = "", int chosen = 0)
    {
        if (_playing.Count > 4 || r.Exhausted) return;
        if (id != "")
        {
            TryTrack(id, chosen);
            return;
        }
        r.Random = true;
        var tracks = r.Book.Candidates(T.Leads[T.Side], "spins").ToList();
        r.Dice.Shuffle(tracks);
        foreach (var track in tracks)
            if (TryTrack(track, chosen)) return;
    }

    bool TryTrack(string id, int chosen)
    {
        if (_playing.Contains(id) || r.Book[id].Does("repeat")) return false;
        var options = Actions.Options(T, r.Book[id].Target);
        if (options.Length == 0) return false;
        int uid = options.Contains(chosen) ? chosen : options[r.Dice.Index(options.Length)];
        var c = T.Make(id);
        r.Emit("spin", c, target: uid);
        _playing.Add(id);
        Play(c, uid);
        _playing.Remove(id);
        return true;
    }
}
