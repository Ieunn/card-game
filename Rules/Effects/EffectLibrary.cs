namespace Encore.Rules;

public delegate void EffectHandler(Resolution r, Piece source, Effect fx, int amount, int target);
internal readonly record struct EffectStep(Effect Definition, EffectHandler Run);

// Bind data to behavior when the book is created. Each game mode may register its own operations.
public sealed class EffectLibrary
{
    readonly Dictionary<string, EffectHandler> _operations = [];

    public EffectLibrary()
    {
        Add("gain", (r, c, _, n, _) => r.Score(n, c));
        Add("steal", (r, c, _, n, _) => r.Score(n, c, steal: true));
        Add("beats", (r, c, _, n, _) =>
        {
            r.T.Beats += n;
            r.Emit("beat", c, n);
        });
        Add("discount", (r, c, fx, n, _) =>
        {
            bool singer = fx.Pool == Pool.Singer;
            if (singer) r.T.Rebate.Singer += n;
            else r.T.Rebate.Record += n;
            r.Emit("discount", c, n);
        });
        Add("draw", (r, _, _, n, _) => r.Hands.Draw(n));
        Add("return", (r, c, _, _, _) => r.Hands.Give(c.Id));
        Add("grow", (_, c, _, n, _) => c.Bonus += n);
        Add("boost", (r, c, fx, n, _) => r.Hands.Boost(c, n, fx.MinCost));
        Add("cut", (r, c, _, n, _) => c.Less = Math.Min(c.Less + n, r.Book[c.Id].Cost));
        Add("choose", (r, _, fx, n, _) => r.Hands.Choose(fx, n));
        Add("gift", (r, _, fx, n, _) => r.Hands.Gift(fx, n));
        Add("scout", (r, _, fx, n, _) => r.Hands.Scout(fx, n));
        Add("spin", (r, _, _, n, _) => r.Records.SpinMany(n));
        Add("repeat", (r, _, _, _, target) => r.Records.Spin(r.T.Last, target));
        Add("remaster", (r, _, _, n, _) =>
        {
            if (r.T.Last != "") r.Records.SpinMany(n, r.T.Last);
        });
        Add("swap", (r, c, _, _, _) =>
        {
            var stage = r.T.Stage;
            if (stage.Count < 2) return;
            (stage[0], stage[^1]) = (stage[^1], stage[0]);
            r.Emit("swap", c);
        });
        Add("summon", (r, _, fx, n, _) => r.Band.Summon(fx, n));
        Add("revive", (r, _, _, _, _) => r.Band.Revive());
        RegisterStageEffects();
    }

    public void Add(string name, EffectHandler handler) => _operations.Add(name, handler);

    internal EffectStep Bind(string id, Effect fx) => _operations.TryGetValue(fx.Op, out var run)
        ? new(fx, run) : throw new ArgumentException($"{id}: unknown effect '{fx.Op}'");

    public void OnMembers(string name, Action<Resolution, Piece, Piece, int> apply)
    {
        Add(name, (r, c, fx, n, target) =>
        {
            var row = r.T.Stage;
            foreach (var member in Stage.Targets(r, c, fx.To, target))
                if (row.Contains(member)) apply(r, c, member, n);
        });
    }

    void RegisterStageEffects()
    {
        OnMembers("echo", (r, _, m, n) =>
        {
            for (int i = 0; i < n; i++) r.Band.Sing(m, again: true);
        });
        OnMembers("finals", (r, _, m, n) =>
        {
            for (int i = 0; i < n; i++) r.Fire(m, Trigger.Exit);
        });
        OnMembers("raise", (r, c, m, n) =>
        {
            m.Bonus += n;
            r.Emit("boost", c, n, targets: [m.Uid]);
        });
        OnMembers("tune", (r, _, m, n) =>
        {
            m.Less += n;
            r.Emit("discount", m, n);
        });
        OnMembers("exit", (r, _, m, _) => r.Band.Leave(m));
        OnMembers("chorus", (r, _, m, _) => r.Score(r.Actions.Value(m), m));
        OnMembers("cash", (r, _, m, _) =>
        {
            r.Score(r.Actions.Value(m), m);
            r.Band.Leave(m);
        });
        OnMembers("copy", (r, _, m, _) => r.Hands.Give(m.Id, bonus: m.Bonus));
        OnMembers("bounce", (r, _, m, n) =>
        {
            r.T.Stage.Remove(m);
            r.Emit("bounce", m);
            r.Hands.Give(m.Id, n, m.Bonus);
        });
    }
}
