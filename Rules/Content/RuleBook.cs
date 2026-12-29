using System.Collections.Frozen;

namespace Encore.Rules;

// Built once per rule set. Sessions sharing a book never share mutable match state.
public sealed class RuleBook
{
    public Settings Rules { get; }
    public IReadOnlyDictionary<string, Definition> Cards { get; }
    public IReadOnlyList<string> OpeningPool { get; }
    readonly FrozenDictionary<string, Definition> _definitions;
    readonly FrozenDictionary<(string Lead, Pool Pool), string[]> _pools;
    readonly FrozenDictionary<string, EffectStep[]> _scripts;

    public Definition this[string id] => _definitions[id];
    internal ReadOnlySpan<EffectStep> Script(string id) => _scripts[id];

    public RuleBook(Settings rules, IReadOnlyDictionary<string, Definition> cards, EffectLibrary? library = null)
    {
        Rules = rules;
        Cards = cards;
        _definitions = cards.Concat(rules.Leads).Concat(rules.Talents).ToFrozenDictionary();
        library ??= new();
        _scripts = _definitions.ToFrozenDictionary(p => p.Key, p =>
        {
            if (p.Value == null) throw new ArgumentException($"Missing definition for {p.Key}");
            return Array.ConvertAll(p.Value.Effects, fx => library.Bind(p.Key, fx));
        });

        OpeningPool = cards.Where(p => p.Value.Musician && p.Value.Genre == "").Select(p => p.Key).ToArray();
        var pools = new Dictionary<(string, Pool), string[]>();
        foreach (var lead in rules.Leads.Keys)
        {
            var all = cards.Keys.Where(id => Allowed(id, lead)).ToArray();
            pools[(lead, Pool.All)] = all;
            pools[(lead, Pool.Singer)] = all.Where(id => cards[id].Musician).ToArray();
            var records = pools[(lead, Pool.Record)] = all.Where(id => !cards[id].Musician).ToArray();
            pools[(lead, Pool.Spins)] = records.Where(id => !cards[id].Does("repeat") && !cards[id].Does("spin")).ToArray();
        }
        _pools = pools.ToFrozenDictionary();
    }

    public bool Allowed(string id, string lead) =>
        Cards.TryGetValue(id, out var d) && Rules.Leads.TryGetValue(lead, out var l)
        && (d.Genre == "" || d.Genre == l.Genre);

    public bool ValidDeck(Deck deck)
    {
        if (deck.Cards.Length != Rules.DeckSize || !Rules.Leads.ContainsKey(deck.Lead)) return false;
        var counts = new Dictionary<string, int>();
        foreach (var id in deck.Cards)
        {
            if (id is null || !Allowed(id, deck.Lead)) return false;
            var count = counts.GetValueOrDefault(id) + 1;
            if (count > Rules.Copies) return false;
            counts[id] = count;
        }
        return true;
    }

    public IReadOnlyList<string> Candidates(string lead, Pool pool, int? price = null)
    {
        var ids = _pools[(lead, pool)];
        return price == null ? ids : ids.Where(id => Cards[id].Cost == price).ToArray();
    }
}
