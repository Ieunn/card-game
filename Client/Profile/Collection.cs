using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

public sealed class Collection
{
    readonly ClientContent _content;
    readonly Action _save;
    readonly List<Band> _bands = [];

    public int Selected { get; private set; }
    public int Opponent { get; private set; } = -1;
    public string Level { get; private set; }
    public bool Full => _bands.Count >= _content.Collection.SetLimit;
    public IReadOnlyList<Band> Bands => _bands;
    public Band Current => _bands.Count == 0 ? _content.Catalog.Presets[_content.Collection.DefaultSet] : _bands[Selected];

    internal Collection(ClientContent content, PlayerData? data, Action save)
    {
        _content = content;
        _save = save;
        var presets = content.Catalog.Presets;
        Level = data != null && content.Practice.Rivals.ContainsKey(data.Level)
            ? data.Level : content.Practice.DefaultRival;
        if (data == null)
        {
            _bands.AddRange(presets.Values);
            Selected = _bands.FindIndex(b => b.Preset == content.Collection.DefaultSet);
            return;
        }

        // A content update refreshes unedited presets. Keep the selected identities across removals.
        for (int i = 0; i < data.Bands.Length && !Full; i++)
        {
            var band = data.Bands[i];
            if (band is { Preset: { } id, Edited: false })
            {
                if (!presets.TryGetValue(id, out band)) continue;
            }
            else
            {
                if (!content.Catalog.Book.ValidDeck(band)) continue;
                if (band.Preset is { } removed && !presets.ContainsKey(removed)) band = band with { Preset = null };
            }
            if (i == data.Selected) Selected = _bands.Count;
            if (i == data.Opponent) Opponent = _bands.Count;
            _bands.Add(band);
        }
    }

    public int Find(Deck deck) => _bands.FindIndex(b => b.Matches(deck));

    public void Select(int index)
    {
        if (Selected == index) return;
        Selected = index;
        _save();
    }

    public void Lineup(int index, int opponent, string level)
    {
        if ((Selected, Opponent, Level) == (index, opponent, level)) return;
        (Selected, Opponent, Level) = (index, opponent, level);
        _save();
    }

    public void Remove(int index)
    {
        _bands.RemoveAt(index);
        Selected = Shift(Selected, 0);
        Opponent = Shift(Opponent, -1);
        _save();

        int Shift(int i, int empty) => i == index ? empty : i > index ? i - 1 : i;
    }

    public int Adopt(Band preset)
    {
        int known = Find(preset);
        if (known >= 0) { Select(known); return known; }
        if (_bands.Any(b => b.Preset == preset.Preset)) return -1;
        return Store(preset, -1);
    }

    public BandDraft Edit(int index, bool preset = false) => new(this, _content,
        preset ? _content.Catalog.Presets.Values.ElementAt(index) : _bands[index], preset ? -1 : index);

    public BandDraft Import(Band source, Language text)
    {
        int index = Find(source);
        if (index >= 0) return Edit(index);
        var draft = new BandDraft(this, _content, source, -1);
        draft.Compose(text, false);
        return draft;
    }

    internal int Store(Band band, int index)
    {
        if (index < 0)
        {
            if (Full) return -1;
            index = _bands.Count;
            _bands.Add(band);
        }
        else _bands[index] = band;
        Selected = index;
        _save();
        return index;
    }
}
