using Encore.Client;
using Encore.Rules;
using Godot;
using Map = Godot.Collections.Dictionary;

namespace Encore.GodotHost;

public partial class DraftPort : RefCounted
{
    readonly PlayerPort _player;
    readonly BandDraft _draft;
    public Map Band { get; private set; }
    public bool Dirty => _draft.Dirty;
    public bool Full => _draft.Full;
    public int Index => _draft.Index;
    public bool Known => _player.Player.Collection.Find(_draft.Band) >= 0;

    internal DraftPort(PlayerPort player, BandDraft draft)
    {
        _player = player;
        _draft = draft;
        Band = ViewData.Band(draft.Band);
    }

    void Refresh() => Band = ViewData.Band(_draft.Band);

    public int ExcludedBy(string lead) => _draft.ExcludedBy(lead);
    public bool CanAdd(string id) => _draft.CanAdd(id);

    public Map Filter(string kind, string affinity, int cost)
    {
        var items = _draft.Filter(Enum.Parse<Pool>(kind, true), affinity, cost);
        return new() { ["cards"] = ViewData.Strings(items.Cards), ["prices"] = ViewData.Numbers(items.Prices) };
    }

    public void Compose(bool empty)
    {
        _draft.Compose(_player.Player.Language, empty);
        Refresh();
    }

    public void Reset() { _draft.Reset(); Refresh(); }
    public void Clear() { _draft.Clear(); Refresh(); }
    public void ChangeLead(string lead) { _draft.ChangeLead(lead); Refresh(); }

    public string Modify(string id, bool add, string incoming)
    {
        var result = _draft.Modify(id, add, incoming);
        if (result is Change.Add or Change.Remove or Change.Replace) Refresh();
        return result.ToString().ToLowerInvariant();
    }

    public int Commit(string name)
    {
        int result = _draft.Commit(name, _player.Player.Language);
        if (result >= 0) _player.Refresh();
        return result;
    }

    public int Adopt()
    {
        int index = _player.Player.Collection.Adopt(_draft.Band);
        if (index >= 0) _player.Refresh();
        return index;
    }
}
