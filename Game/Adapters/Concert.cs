using System.Text.Json;
using Encore.Client;
using Encore.Shared;
using Godot;
using Map = Godot.Collections.Dictionary;

namespace Encore.GodotHost;

// Composition root. Content and services change together, between matches.
public partial class Concert : RefCounted
{
    Releases _releases = null!;
    ClientContent _content = null!;
    PracticeRoom _practice = null!;
    ProfileStore? _store;
    SeatCache? _cache;
    OnlineSettings? _network;
    string _trustFolder = "";
    public PlayerPort Player { get; private set; } = null!;
    public NetworkPort? Online { get; private set; }
    public Map Presentation { get; private set; } = null!;

    public static string ContentPath() => OS.HasFeature("editor")
        ? Path.GetFullPath(Path.Combine(ProjectSettings.GlobalizePath("res://"), "..", "Content"))
        : Path.Combine(Path.GetDirectoryName(OS.GetExecutablePath())!, "data");

    public void Start(string dataRoot, string savePath, string settingsFile, string cachePath)
    {
        var root = dataRoot == "" ? ContentPath() : ProjectSettings.GlobalizePath(dataRoot);
        _releases = new(root);
        if (savePath != "") _store = new(ProjectSettings.GlobalizePath(savePath));
        if (settingsFile != "")
        {
            string file = ProjectSettings.GlobalizePath(settingsFile);
            _network = JsonSerializer.Deserialize<OnlineSettings>(File.ReadAllBytes(file), Data.Json)!;
            _trustFolder = Path.GetDirectoryName(file)!;
            _cache = new(cachePath == "" ? null : ProjectSettings.GlobalizePath(cachePath), _network);
        }
        var saved = _cache?.Read();
        Activate(_releases.Open(saved?.Release), _store?.Read(), saved?.Key);
    }

    void Activate(ClientContent content, PlayerData? saved, string? key)
    {
        var player = new Player(content, saved, _store == null ? null : _store.Save);
        var presentation = ViewData.Catalog(content);
        var port = new PlayerPort(player, content);
        NetworkPort? online = null;
        if (_network != null)
        {
            var gateway = new Gateway(_network, () => new WebSocketTransport(_trustFolder), _cache!,
                content.Catalog.Signature, content.Release.Revision, key);
            online = new(new Matchmaking(player, gateway, (int)content.Tempo["catch_up_limit"]));
        }

        Online?.Link.Dispose();
        _content = content;
        _practice = new(content, player);
        Player = port;
        Presentation = presentation;
        Online = online;
    }

    public MatchPort Play(bool demo, int seed) => new(_practice.Start(demo, seed < 0 ? Random.Shared.Next() : seed));
    public MatchPort Lesson() => new(_practice.Lesson());
    public MatchPort Resume() => new(_practice.Resume());
    public MatchPort Repeat(MatchPort previous) => new(_practice.Repeat((LocalMatch)previous.Session));

    public bool Tick(double elapsed, bool atHome)
    {
        Online?.Pump();
        if (!atHome || Online is { Link.Idle: false } || Online?.Match != null) return false;
        try
        {
            if (_releases.Poll(_content, elapsed) is not { } next) return false;
            Activate(next, Player.Player.Snapshot(), null);
            return true;
        }
        catch (Exception e) when (e is IOException or InvalidDataException or JsonException or ArgumentException or KeyNotFoundException)
        {
            GD.PushWarning($"Content update rejected: {e.Message}");
            return false;
        }
    }

    public string SaveError() => _store?.TakeError() ?? "";

    public void Shutdown()
    {
        Online?.Link.Dispose();
        _store?.Dispose();
    }
}
