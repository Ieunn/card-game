using Encore.Shared;

namespace Encore.Client;

public sealed record Outfits(int Tickets, string[] Owned, Dictionary<string, string> Worn);

public sealed class Wardrobe
{
    readonly Shop _shop;
    readonly HashSet<string> _owned;
    readonly Dictionary<string, string> _worn;
    public int Tickets { get; private set; }
    public IReadOnlySet<string> Owned => _owned;
    public IReadOnlyDictionary<string, string> Worn => _worn;

    internal Wardrobe(Shop shop, Outfits? saved)
    {
        _shop = shop;
        _owned = saved == null ? [] : saved.Owned.Where(shop.Packs.ContainsKey).ToHashSet();
        _worn = saved?.Worn.Where(p => _owned.Contains(p.Value) && shop.Packs[p.Value].Type == p.Key)
            .ToDictionary() ?? [];
        Tickets = saved?.Tickets ?? shop.Tickets;
    }

    public bool CanEquip(string id) => _owned.Contains(id) || Tickets >= _shop.Packs[id].Price;

    internal bool Select(string id)
    {
        if (!CanEquip(id)) return false;
        var pack = _shop.Packs[id];
        if (_owned.Add(id)) Tickets -= pack.Price;
        if (_worn.GetValueOrDefault(pack.Type) == id) _worn.Remove(pack.Type);
        else _worn[pack.Type] = id;
        return true;
    }

    internal Outfits Snapshot() => new(Tickets, [.. _owned], new(_worn));
}
