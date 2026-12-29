using System.Security.Cryptography;
using Encore.Rules;

namespace Encore.Shared;

// One content load is shared by all new matches. Only gameplay inputs identify the rules.
public sealed class Catalog
{
    sealed record Gameplay(Settings Rules, IReadOnlyDictionary<string, Definition> Cards);

    public RuleBook Book { get; }
    public IReadOnlyDictionary<string, Band> Presets { get; }
    public Shop Shop { get; }
    public string Signature { get; }

    public static Catalog Load(string root, EffectLibrary? library = null)
    {
        var folder = Path.Combine(root, "shared");
        return new(Data.Load<Settings>(folder, "show"),
            Data.Load<Dictionary<string, Definition>>(folder, "cards"),
            Data.Load<Dictionary<string, Band>>(folder, "sets"), Data.Load<Shop>(folder, "shop"), library);
    }

    public Catalog(Settings rules, IReadOnlyDictionary<string, Definition> cards,
        IReadOnlyDictionary<string, Band> presets, Shop shop, EffectLibrary? library = null)
    {
        Book = new(rules, cards, library);
        Presets = presets.ToDictionary(p => p.Key, p => p.Value with { Preset = p.Key });
        Shop = shop;
        CheckReferences();
        Signature = Convert.ToHexStringLower(SHA256.HashData(Data.Encode(new Gameplay(rules, cards))));
    }

    void CheckReferences()
    {
        var s = Book.Rules;
        if (s.Goal < 1 || s.ReopenSize < 1 || s.DeckSize < 1 || s.HandLimit < s.Opening)
            throw new InvalidDataException("Invalid goal, deck, hand or stage size");
        if (s.StartBeats.Length != 2 || s.Gifts.Length != 2 || s.BonusDraw.Length != 2
            || s.DeckSize < 2 * s.Opening || s.Gifts.SelectMany(g => g).Any(id => !Book.Cards.ContainsKey(id)))
            throw new InvalidDataException("Invalid opening hands or gifts");
        if (Math.Max(s.ReopenSize, s.StartStage) > Math.Min(Book.OpeningPool.Count, s.StageSize))
            throw new InvalidDataException("Not enough opening musicians or stage slots");
        foreach (var (id, lead) in s.Leads)
            if (lead.Talents.Length == 0 || lead.Talents.Any(t => !s.Talents.ContainsKey(t)))
                throw new InvalidDataException($"Unknown talent for {id}");
        foreach (var (id, deck) in Presets)
            if (!Book.ValidDeck(deck) || deck.Cover is { } cover && !Book.Cards.ContainsKey(cover))
                throw new InvalidDataException($"Invalid set {id}");
        foreach (var (id, pack) in Shop.Packs)
            if (pack.Type is not ("outfit" or "sleeve") || pack.Price < 0)
                throw new InvalidDataException($"Invalid pack {id}");
    }
}
