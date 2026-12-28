namespace Encore.Rules;

internal sealed class Effects(Resolution r)
{
    Table T => r.T;

    int Count(Effect f) => f.Per switch
    {
        "stage" => T.Stage.Count,
        "played" => Math.Max(0, T.Played - 1),
        "others" => Math.Max(0, T.Stage.Count - 1),
        "hand" => T.Hands[T.Side].Count,
        "musicians" => T.Hands[T.Side].Count(c => r.Book[c.Id].Musician),
        "big" => T.Hands[T.Side].Count(c => r.Book[c.Id].Cost >= f.MinCost),
        _ => 1
    };

    public void Apply(Piece c, Effect f, int target)
    {
        int n = (f.N ?? 1) * Count(f);
        switch (f.Op)
        {
            case "gain": case "steal": r.Score(n, c, f.Op == "steal"); break;
            case "beats":
                T.Beats += n;
                r.Emit("beat", c, n);
                break;
            case "discount":
                if (f.Pool == "singer") T.Rebate.Singer += n;
                else T.Rebate.Record += n;
                r.Emit("discount", c, n, pool: f.Pool);
                break;
            case "draw": r.Hands.Draw(n); break;
            case "return": r.Hands.Give(c.Id); break;
            case "grow": c.Bonus += n; break;
            case "boost": r.Hands.Boost(c, n, f.MinCost ?? 0); break;
            case "cut": c.Less = Math.Min(c.Less + n, r.Book[c.Id].Cost); break;
            case "choose": r.Hands.Choose(c, f, n); break;
            case "gift": r.Hands.Gift(f, n); break;
            case "scout": r.Hands.Scout(f, n); break;
            case "spin":
                for (int i = 0; i < n; i++) r.Records.Spin();
                break;
            case "repeat": r.Records.Spin(T.Last, target); break;
            case "remaster":
                var track = T.Last;
                if (track != "")
                    for (int i = 0; i < n; i++) r.Records.Spin(track);
                break;
            case "swap":
                if (T.Stage.Count < 2) break;
                (T.Stage[0], T.Stage[^1]) = (T.Stage[^1], T.Stage[0]);
                r.Emit("swap", c);
                break;
            case "summon": r.Band.Summon(f); break;
            case "revive": r.Band.Revive(); break;
            case "lucky": break; // Consumed by the coin flip.
            default:
                if (f.To == "random_other") r.Random = true;
                foreach (var member in Stage.Targets(T.Stage, c, f.To, target, ref r.Dice))
                    if (T.Stage.Contains(member)) OnMember(c, member, f.Op, n);
                break;
        }
    }

    void OnMember(Piece source, Piece member, string op, int n)
    {
        switch (op)
        {
            case "echo":
                for (int i = 0; i < n; i++) r.Band.Sing(member, again: true);
                break;
            case "finals":
                for (int i = 0; i < n; i++) r.Fire(member, "exit");
                break;
            case "raise":
                member.Bonus += n;
                r.Emit("boost", source, n, targets: [member.Uid]);
                break;
            case "tune":
                member.Less += n;
                r.Emit("discount", member, n, pool: "singer");
                break;
            case "exit": r.Band.Leave(member); break;
            case "cash":
            case "chorus":
                r.Score(r.Actions.Value(member), member);
                if (op == "cash") r.Band.Leave(member);
                break;
            case "copy": r.Hands.Give(member.Id, bonus: member.Bonus); break;
            case "bounce":
                T.Stage.Remove(member);
                r.Emit("bounce", member);
                r.Hands.Give(member.Id, n, member.Bonus);
                break;
        }
    }
}
