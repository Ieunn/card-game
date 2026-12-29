using Encore.Client;
using Encore.Rules;
using Encore.Shared;
using GArray = Godot.Collections.Array;
using Map = Godot.Collections.Dictionary;

namespace Encore.GodotHost;

internal static class ViewData
{
    public static GArray Strings(IEnumerable<string> source)
    {
        var result = new GArray();
        foreach (var value in source) result.Add(value);
        return result;
    }

    public static GArray Numbers(IEnumerable<int> source)
    {
        var result = new GArray();
        foreach (int value in source) result.Add(value);
        return result;
    }

    public static Map Pairs(IEnumerable<KeyValuePair<string, string>> source)
    {
        var result = new Map();
        foreach (var (key, value) in source) result[key] = value;
        return result;
    }

    public static Map Band(Band band)
    {
        var map = new Map { ["lead"] = band.Lead, ["cards"] = Strings(band.Cards) };
        if (band.Name != null) map["name"] = band.Name;
        if (band.Cover != null) map["cover"] = band.Cover;
        if (band.Preset != null) map["preset"] = band.Preset;
        if (band.Style != null) map["style"] = Pairs(band.Style);
        return map;
    }

    public static GArray Bands(IEnumerable<Band> bands)
    {
        var result = new GArray();
        foreach (var band in bands) result.Add(Band(band));
        return result;
    }

    public static Map Catalog(ClientContent content)
    {
        var book = content.Catalog.Book;
        var rules = book.Rules;
        var design = content.Display;
        object Card(KeyValuePair<string, Definition> entry)
        {
            var d = entry.Value;
            var art = design.Art[entry.Key];
            return new { d.Cost, d.Value, Genre = d.Genre == "" ? null : d.Genre,
                art.Art, art.Sound, art.Accent, art.Portrait };
        }

        return ColdData.Export(new
        {
            content.Folder,
            Revision = content.Release.Revision,
            content.Catalog.Signature,
            Cards = book.Cards.ToDictionary(p => p.Key, Card),
            Rules = new
            {
                rules.Goal, rules.DeckSize, rules.Copies, rules.StageSize,
                Leads = rules.Leads.ToDictionary(p => p.Key, Card),
                Talents = rules.Talents.ToDictionary(p => p.Key, Card),
                Rivals = content.Practice.Rivals.Keys,
                design.Genres, design.Speeds, design.VolumeSteps, content.Collection.NameLimit
            },
            content.Mix, content.Tempo, design.Lettering, content.Catalog.Shop,
            Words = content.Languages.ToDictionary(p => p.Key, p => p.Value.Words),
            Lines = content.Languages.ToDictionary(p => p.Key, p => p.Value.Lines)
        }).AsGodotDictionary();
    }
}
