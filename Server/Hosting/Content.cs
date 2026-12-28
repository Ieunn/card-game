using Encore.Rules;

namespace Encore.Server;

internal sealed record Content(RuleBook Book, Dictionary<string, string> Styles)
{
    sealed record Style(string Type);
    sealed record Shop(Dictionary<string, Style> Packs);

    public static Content Load(string path, string? defaults = null)
    {
        string Read(string name)
        {
            var file = Path.Combine(path, name + ".json");
            if (defaults != null && !File.Exists(file)) file = Path.Combine(defaults, name + ".json");
            return File.ReadAllText(file);
        }
        var book = new RuleBook(Read("cards"), Read("show"), Read("sets"));
        var shop = Data.Read<Shop>(Read("shop"));
        if (shop.Packs.Any(p => p.Value?.Type is not ("outfit" or "sleeve")))
            throw new InvalidDataException("Invalid wardrobe type");
        return new(book, shop.Packs.ToDictionary(k => k.Key, k => k.Value.Type));
    }

    // User names, arbitrary style IDs and client-provided preset labels are never advertised.
    public Band? PublicBand(Band band)
    {
        if (!Book.ValidBand(band)) return null;
        var style = new Dictionary<string, string>();
        if (band.Style != null)
            foreach (var (kind, id) in band.Style)
                if (id != null && Styles.GetValueOrDefault(id) == kind) style[kind] = id;
        string? preset = Book.Presets.FirstOrDefault(x =>
            x.Value.Lead == band.Lead && x.Value.Cards.SequenceEqual(band.Cards)).Key;
        return new Band { Lead = band.Lead, Cards = band.Cards, Style = style, Preset = preset };
    }
}

internal sealed class ContentSource(string root, string defaults)
{
    public (Release, Content) Load()
    {
        var marker = Release.Active(root);
        return (marker, Content.Load(marker.Resolve(root), marker.Revision == Release.Base ? defaults : null));
    }
}
