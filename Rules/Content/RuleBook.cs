using System.Collections.Frozen;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Encore.Rules;

// A book belongs to a release. Rooms keep that exact instance until they finish.
public sealed class RuleBook
{
    public Settings Rules { get; }
    public IReadOnlyDictionary<string, Definition> Cards { get; }
    public IReadOnlyDictionary<string, Band> Presets { get; }
    public string Signature { get; }
    public IReadOnlyList<string> OpeningPool { get; }
    readonly FrozenDictionary<string, Definition> _definitions;
    readonly FrozenDictionary<(string Lead, string Pool), string[]> _pools;
    public Definition this[string id] => _definitions[id];

    public static RuleBook FromDirectory(string path) => new(
        File.ReadAllText(Path.Combine(path, "cards.json")),
        File.ReadAllText(Path.Combine(path, "show.json")),
        File.ReadAllText(Path.Combine(path, "sets.json")));

    public RuleBook(string cards, string show, string sets)
    {
        Cards = Data.Read<Dictionary<string, Definition>>(cards);
        Rules = Data.Read<Settings>(show);
        Presets = Data.Read<Dictionary<string, Band>>(sets);
        RuleValidation.Check(this);
        _definitions = Cards.Concat(Rules.Leads).Concat(Rules.Talents).ToFrozenDictionary();
        // Pool order controls shuffling, so never enumerate a hash index to build it.
        OpeningPool = Cards.Where(p => p.Value.Musician && p.Value.Genre == "").Select(p => p.Key).ToArray();
        var pools = new Dictionary<(string, string), string[]>();
        foreach (var lead in Rules.Leads.Keys)
        {
            var all = Cards.Keys.Where(id => Allowed(id, lead)).ToArray();
            pools[(lead, "all")] = all;
            pools[(lead, "singer")] = all.Where(id => Cards[id].Musician).ToArray();
            var records = pools[(lead, "record")] = all.Where(id => !Cards[id].Musician).ToArray();
            pools[(lead, "spins")] = records.Where(id => !Cards[id].Does("repeat") && !Cards[id].Does("spin")).ToArray();
        }
        _pools = pools.ToFrozenDictionary();
        Signature = Fingerprint(cards, show);
    }

    public bool Allowed(string id, string lead) =>
        Cards.TryGetValue(id, out var d) && Rules.Leads.TryGetValue(lead, out var l)
        && (d.Genre == "" || d.Genre == l.Genre);

    public bool ValidBand(Band band)
    {
        if (band.Cards.Length != Rules.DeckSize || !Rules.Leads.ContainsKey(band.Lead)
            || band.Name is { } name && (string.IsNullOrWhiteSpace(name) || name.EnumerateRunes().Count() > 24)
            || band.Cover is { } cover && !Cards.ContainsKey(cover)) return false;
        var counts = new Dictionary<string, int>();
        foreach (var id in band.Cards)
        {
            if (id is null || !Allowed(id, band.Lead)) return false;
            var count = counts.GetValueOrDefault(id) + 1;
            if (count > Rules.Copies) return false;
            counts[id] = count;
        }
        return true;
    }

    public IReadOnlyList<string> Candidates(string lead, string pool, int price = -1)
    {
        if (!_pools.TryGetValue((lead, pool), out var keys)) return [];
        return price < 0 ? keys : keys.Where(id => Cards[id].Cost == price).ToArray();
    }

    // Keep the schema-6 edition key so existing saves and recorded games remain playable.
    // Bump show.schema when the rules algorithm or random stream changes.
    string Fingerprint(string cards, string show)
    {
        using var c = JsonDocument.Parse(cards);
        using var r = JsonDocument.Parse(show);
        var content = new List<object>();
        foreach (var entries in new[] { c.RootElement, r.RootElement.GetProperty("leads"), r.RootElement.GetProperty("talents") })
            foreach (var entry in entries.EnumerateObject())
            {
                var d = this[entry.Name];
                var effects = entry.Value.GetProperty("effects").EnumerateArray()
                    .Select(f => f.EnumerateObject().OrderBy(p => p.Name, StringComparer.Ordinal)
                        .ToDictionary(p => p.Name, p => p.Value));
                content.Add(new object[] { entry.Name, d.Cost, d.Value ?? 0, d.Target, effects, d.Genre, d.Talents });
            }
        content.AddRange([Rules.Schema, Rules.SoloRound, Rules.DeckSize, Rules.Copies, Rules.StageSize, Rules.StartStage,
            Rules.Opening, Rules.HandLimit, Rules.Draw, Rules.Goal, Rules.StartBeats, Rules.Maximum, Rules.Gifts,
            Rules.BonusDraw, Rules.EffectsLimit]);
        return Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(Data.Write(content))));
    }
}
