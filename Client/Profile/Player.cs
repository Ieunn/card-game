using Encore.Shared;

namespace Encore.Client;

public sealed record PlayerOptions(string Language, double Music, double Effects, bool Muted = false,
    bool Reduced = false, bool Fullscreen = false, int Speed = 0);
public sealed record Result(string[] Leads, int[] Hearts, int Winner, bool Online);
public sealed record PlayerData(PlayerOptions Options, bool Graduated, Band[] Bands, int Selected,
    int Opponent, string Level, int NextFirst, Outfits Outfits, string Rules, Result[] Results,
    Checkpoint? Ongoing = null);

public sealed class Player
{
    readonly ClientContent _content;
    readonly Action<PlayerData>? _save;
    readonly List<Result> _results = [];
    public PlayerOptions Options { get; private set; }
    public bool Graduated { get; private set; }
    public Collection Collection { get; }
    public Wardrobe Wardrobe { get; }
    public int NextFirst { get; private set; }
    public Checkpoint? Ongoing { get; private set; }
    public IReadOnlyList<Result> Results => _results;
    public Language Language => _content.Languages[Options.Language];

    public Player(ClientContent content, PlayerData? data = null, Action<PlayerData>? save = null)
    {
        _content = content;
        _save = save;
        var display = content.Display;
        Options = data == null ? new(display.Languages[0], display.Music, display.Effects) : data.Options with
        {
            Language = content.Languages.ContainsKey(data.Options.Language) ? data.Options.Language : display.Languages[0],
            Speed = Math.Min(data.Options.Speed, display.Speeds.Length - 1)
        };
        Graduated = data?.Graduated ?? false;
        NextFirst = data?.NextFirst ?? content.Practice.StartingPlayer;
        Wardrobe = new(content.Catalog.Shop, data?.Outfits);
        Collection = new(content, data, Save);
        if (data?.Rules == content.Catalog.Signature)
        {
            _results.AddRange(data.Results.Take(content.Collection.HistoryLimit));
            Ongoing = data.Ongoing;
        }
    }

    public Band Equipped() => Collection.Current with { Style = new(Wardrobe.Worn) };

    public bool Equip(string id)
    {
        if (!Wardrobe.Select(id)) return false;
        Save();
        return true;
    }

    public void Configure(PlayerOptions options)
    {
        if (options == Options) return;
        Options = options;
        Save();
    }

    public void ChangeVolume(bool music, int steps)
    {
        int scale = _content.Display.VolumeSteps;
        double Adjust(double value) => Math.Clamp(Math.Round(value * scale, MidpointRounding.AwayFromZero) + steps, 0, scale) / scale;
        Configure(music ? Options with { Music = Adjust(Options.Music), Muted = false }
            : Options with { Effects = Adjust(Options.Effects), Muted = false });
    }

    public void NextSpeed() => Configure(Options with { Speed = (Options.Speed + 1) % _content.Display.Speeds.Length });

    public void NextLanguage()
    {
        var choices = _content.Display.Languages;
        Configure(Options with { Language = choices[(Array.IndexOf(choices, Options.Language) + 1) % choices.Length] });
    }

    public void Graduate()
    {
        if (Graduated) return;
        Graduated = true;
        Save();
    }

    internal void Remember(Checkpoint match, bool rotate = false)
    {
        if (rotate) NextFirst = 1 - NextFirst;
        Ongoing = match;
        Save();
    }

    internal void Record(Snapshot state, bool online, bool clearPractice = false)
    {
        if (clearPractice) Ongoing = null;
        _results.Insert(0, new(state.Leads, state.Board.Hearts, state.Winner, online));
        if (_results.Count > _content.Collection.HistoryLimit) _results.RemoveAt(_results.Count - 1);
        Save();
    }

    public PlayerData Snapshot() => new(Options, Graduated, [.. Collection.Bands], Collection.Selected,
        Collection.Opponent, Collection.Level, NextFirst, Wardrobe.Snapshot(), _content.Catalog.Signature,
        [.. _results], Ongoing);

    void Save() => _save?.Invoke(Snapshot());
}
