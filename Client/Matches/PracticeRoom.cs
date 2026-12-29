using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

public sealed record Pairing(int Seed, Band[] Bands, string Level, int First);
public sealed record Checkpoint(Pairing Pair, Table Table);

public sealed class PracticeRoom(ClientContent content, Player player)
{
    public LocalMatch Start(bool demo, int seed)
    {
        var roster = player.Collection;
        var bands = roster.Bands;
        var sets = content.Practice.Sets;
        var rival = bands.Count == 0 ? content.Catalog.Presets[sets[seed % sets.Length]]
            : bands[roster.Opponent >= 0 ? roster.Opponent : seed % bands.Count];
        var pair = new Pairing(seed, [player.Equipped(), rival], roster.Level, demo ? seed % 2 : player.NextFirst);
        var session = new LocalMatch(content, player, pair, demo ? MatchMode.Demo : MatchMode.Play, !demo);
        if (!demo) player.Remember(session.Checkpoint, rotate: true);
        return session;
    }

    public LocalMatch Lesson()
    {
        var score = content.Lesson;
        var sets = content.Catalog.Presets;
        var starter = sets[score.Band] with { Style = new(player.Wardrobe.Worn) };
        var pair = new Pairing(score.Seed, [starter, sets[score.Rival]], content.Practice.DefaultRival, 0);
        return new(content, player, pair, MatchMode.Lesson, false);
    }

    public LocalMatch Resume()
    {
        var saved = player.Ongoing!;
        var pair = saved.Pair;
        if (!content.Practice.Rivals.ContainsKey(pair.Level))
            pair = pair with { Level = content.Practice.DefaultRival };
        return new(content, player, pair, MatchMode.Play, true, saved.Table);
    }

    public LocalMatch Repeat(LocalMatch previous)
    {
        var session = new LocalMatch(content, player, previous.Pair, MatchMode.Play, previous.AutoSave);
        if (session.AutoSave) player.Remember(session.Checkpoint);
        return session;
    }
}
