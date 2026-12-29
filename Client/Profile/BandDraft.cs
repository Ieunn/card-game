using System.Text;
using Encore.Rules;
using Encore.Shared;

namespace Encore.Client;

public enum Change { Ignore, Limit, Choose, Cancel, Replace, Add, Remove }
public sealed record Selection(string[] Cards, int[] Prices);

public sealed class BandDraft
{
    readonly Collection _owner;
    readonly ClientContent _content;
    readonly List<string> _cards = [];
    int _index;
    Band _source;
    RuleBook Book => _content.Catalog.Book;

    internal BandDraft(Collection owner, ClientContent content, Band source, int index)
    {
        _owner = owner;
        _content = content;
        _source = source;
        _index = index;
        _cards.AddRange(source.Cards);
    }

    public int Index => _index;
    public bool Dirty { get; private set; }
    public Band Band => _source with { Cards = [.. _cards] };
    public bool Full => _cards.Count == Book.Rules.DeckSize;
    public int ExcludedBy(string lead) => _cards.Count(id => !Book.Allowed(id, lead));

    public void Compose(Language text, bool empty)
    {
        _index = -1;
        if (empty)
        {
            _cards.Clear();
            int number = _owner.Bands.Count(b => b.Preset == null) + 1;
            _source = new(_source.Lead, []) { Name = text.Words["userband"].Replace("{n}", number.ToString()) };
        }
        else
        {
            var title = text.Words["copy.title"].Replace("{title}", text.Title(_source));
            _source = _source with { Name = Limit(title), Preset = null, Style = null };
        }
    }

    string Limit(string name) => string.Concat(name.EnumerateRunes().Take(_content.Collection.NameLimit));

    public void Reset()
    {
        _source = _content.Catalog.Presets[_source.Preset!];
        _cards.Clear();
        _cards.AddRange(_source.Cards);
        Dirty = true;
    }

    public void Clear()
    {
        _cards.Clear();
        Dirty = true;
    }

    public void ChangeLead(string lead)
    {
        _source = _source with { Lead = lead };
        _cards.RemoveAll(id => !Book.Allowed(id, lead));
        Dirty = true;
    }

    public Selection Filter(Pool type, string affinity, int cost)
    {
        var all = Book.Candidates(_source.Lead, type)
            .Where(id => affinity == "" || (Book[id].Genre != "") == (affinity == "genre"))
            .OrderBy(id => Book[id].Cost).ToArray();
        return new(cost < 0 ? all : all.Where(id => Book[id].Cost == cost).ToArray(),
            all.Select(id => Book[id].Cost).Distinct().ToArray());
    }

    public bool CanAdd(string id) => Book.Allowed(id, _source.Lead) && _cards.Count(x => x == id) < Book.Rules.Copies;

    public Change Modify(string id, bool add, string incoming = "")
    {
        if (add)
        {
            if (!CanAdd(id)) return Change.Limit;
            if (Full) return Change.Choose;
            _cards.Add(id);
        }
        else
        {
            int index = _cards.IndexOf(id);
            if (index < 0) return Change.Ignore;
            if (incoming == "") _cards.RemoveAt(index);
            else
            {
                if (incoming == id) return Change.Cancel;
                if (!CanAdd(incoming)) return Change.Limit;
                _cards[index] = incoming;
                Dirty = true;
                return Change.Replace;
            }
        }
        Dirty = true;
        return add ? Change.Add : Change.Remove;
    }

    public int Commit(string label, Language text)
    {
        if (!Full) return -1;
        var entry = Band;
        var name = label.Trim();
        if (name.Length > 0 && name != text.Title(entry)) entry = entry with { Name = Limit(name) };
        if (entry.Cover == null || !_cards.Contains(entry.Cover)) entry = entry with { Cover = _cards[0] };
        int index = _owner.Store(entry with { Edited = true }, _index);
        if (index >= 0) { _index = index; Dirty = false; }
        return index;
    }
}
