using Encore.Client;
using Godot;
using Map = Godot.Collections.Dictionary;
using GArray = Godot.Collections.Array;

namespace Encore.GodotHost;

// Commands own persistence. Screen data is detached and refreshed only when its source changes.
public partial class PlayerPort : RefCounted
{
    internal Player Player { get; }
    Collection Roster => Player.Collection;
    public Map Options { get; private set; }
    public GArray Bands { get; private set; } = [];
    public GArray Presets { get; }
    public Map Wardrobe { get; private set; } = [];
    public int Selected => Roster.Selected;
    public int Opponent => Roster.Opponent;
    public string Level => Roster.Level;
    public bool Full => Roster.Full;
    public bool Ongoing => Player.Ongoing != null;
    public bool Graduated => Player.Graduated;

    internal PlayerPort(Player player, ClientContent content)
    {
        Player = player;
        Presets = ViewData.Bands(content.Catalog.Presets.Values);
        Options = ColdData.Export(player.Options).AsGodotDictionary();
        Refresh();
        RefreshWardrobe();
    }

    internal void Refresh() => Bands = ViewData.Bands(Roster.Bands);

    void RefreshWardrobe()
    {
        var items = Player.Wardrobe;
        Wardrobe = new Map
        {
            ["tickets"] = items.Tickets,
            ["owned"] = ViewData.Strings(items.Owned),
            ["worn"] = ViewData.Pairs(items.Worn)
        };
    }

    public GArray History() => ColdData.Export(Player.Results).AsGodotArray();
    public void Graduate() => Player.Graduate();
    public void Use(int index) => Roster.Select(index);
    public void Lineup(int index, int opponent, string level) => Roster.Lineup(index, opponent, level);

    public bool CanEquip(string id) => Player.Wardrobe.CanEquip(id);

    public bool Equip(string id)
    {
        if (!Player.Equip(id)) return false;
        RefreshWardrobe();
        return true;
    }

    public void Remove(int index)
    {
        Roster.Remove(index);
        Refresh();
    }

    public DraftPort Edit(int index, bool preset) => new(this, Roster.Edit(index, preset));

    public DraftPort Import(MatchPort match, int seat) =>
        new(this, Roster.Import(match.Session.Bands![seat], Player.Language));

    public bool HasBand(MatchPort match, int seat) => Roster.Find(match.Session.Bands![seat]) >= 0;

    public void Setting(string key, int change = 0)
    {
        var prefs = Player.Options;
        switch (key)
        {
            case "lang": Player.NextLanguage(); break;
            case "music" or "effects": Player.ChangeVolume(key == "music", change); break;
            case "fullscreen": Player.Configure(prefs with { Fullscreen = !prefs.Fullscreen }); break;
            case "mute": Player.Configure(prefs with { Muted = !prefs.Muted }); break;
            case "motion": Player.Configure(prefs with { Reduced = !prefs.Reduced }); break;
            case "pace": Player.NextSpeed(); break;
        }
        Options = ColdData.Export(Player.Options).AsGodotDictionary();
    }
}
