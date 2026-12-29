using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

// Card text is rendered once per language when the content changes.
public sealed class Language
{
    public IReadOnlyDictionary<string, string> Words { get; }
    public IReadOnlyDictionary<string, string> Lines { get; }

    internal Language(Dictionary<string, string> words, RuleBook book)
    {
        Words = words;
        Lines = book.Cards.Concat(book.Rules.Leads).Concat(book.Rules.Talents)
            .ToDictionary(p => p.Key, p => Describe(p.Key, p.Value));
    }

    public string Title(Band band) => band.Name ?? (band.Preset is { } key && Words.TryGetValue("set." + key, out var title)
        ? title : Words["their.band"].Replace("{lead}", Words[band.Lead]));

    string Describe(string key, Definition card)
    {
        var text = Words["act." + key];
        var digits = Words["digits"];
        string Number(int n) => n >= 0 && n < digits.Length ? digits[n].ToString() : n.ToString();
        text = text.Replace("{lucky}", Number(card.Lucky));
        for (int i = 0; i < card.Effects.Length; i++)
        {
            var fx = card.Effects[i];
            string suffix = i == 0 ? "" : (i + 1).ToString();
            Replace("n", fx.N);
            Replace("flip", fx.Flip);
            Replace("price", fx.Price);
            Replace("min_cost", fx.MinCost);
            Replace("less", fx.Less);

            void Replace(string field, int? amount)
            {
                if (amount is not { } n) return;
                var label = field + suffix;
                string value = Number(n);
                text = text.Replace("{" + label + "}", value).Replace("{" + label + "_s}", n == 1 ? "" : "s");
                if (field != "n") return;
                string times = Words[n switch { 1 => "count.once", 2 => "count.twice", _ => "count.more" }];
                text = text.Replace("{" + label + "_times}", times.Replace("{n}", value));
            }
        }
        if (text.Contains('{')) throw new InvalidDataException($"Unresolved placeholder in act.{key}");
        return text;
    }
}
