using System.Collections.Frozen;
using System.Security.Cryptography;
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
        var gameplay = JsonSerializer.SerializeToUtf8Bytes(new { Cards, Rules }, Data.Json);
        Signature = Convert.ToHexStringLower(SHA256.HashData(gameplay));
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
}
