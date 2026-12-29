using Encore.Shared;

namespace Encore.Client;

public sealed record CollectionSettings(string DefaultSet, int SetLimit, int NameLimit, int HistoryLimit);
public enum LessonAction { Hand, Stage, Pass }
public sealed record LessonStep(LessonAction Action, string? Card = null);
public sealed record Lesson(string Band, string Rival, int Seed, LessonStep[] RivalScript, string[][] Hands,
    string[] Next, int[] Needed, int Beats, int[] Rounds, double[] Pauses);
public sealed record Design(string Sound, string? Art = null, string? Portrait = null, string? Accent = null);
public sealed record DisplaySettings(string[] Languages, double[] Speeds, Dictionary<string, string> Genres,
    Dictionary<string, string> Accents, Dictionary<string, Design> Art, Dictionary<string, string> Lettering,
    int VolumeSteps, double Music, double Effects);
public sealed record Mix(double Bed, string[] Playlist, Dictionary<string, double> Clips,
    Dictionary<string, double> Bpm, int Channels);

public sealed class ClientContent
{
    public string Folder { get; }
    public Release Release { get; }
    public Catalog Catalog { get; }
    public PracticeSettings Practice { get; }
    public CollectionSettings Collection { get; }
    public DisplaySettings Display { get; }
    public Lesson Lesson { get; }
    public Mix Mix { get; }
    public Dictionary<string, double> Tempo { get; }
    public IReadOnlyDictionary<string, Language> Languages { get; }

    public ClientContent(string root, Release release)
    {
        Release = release;
        Folder = release.Resolve(root);
        Catalog = Catalog.Load(Folder);
        var local = Path.Combine(Folder, "client");
        Practice = Data.Load<PracticeSettings>(local, "practice");
        Collection = Data.Load<CollectionSettings>(local, "collection");
        Display = Data.Load<DisplaySettings>(local, "display");
        Lesson = Data.Load<Lesson>(local, "soundcheck");
        Mix = Data.Load<Mix>(local, "mix");
        Tempo = Data.Load<Dictionary<string, double>>(local, "tempo");
        Languages = Display.Languages.ToDictionary(code => code,
            code => new Language(Data.Load<Dictionary<string, string>>(local, code), Catalog.Book));
        BindContent();
    }

    void BindContent()
    {
        if (Display.Languages.Length == 0 || Display.Speeds.Length == 0 || Display.Speeds.Any(s => s <= 0) || Display.VolumeSteps < 1)
            throw new InvalidDataException("Provide a language, positive playback speeds and volume steps");
        var sets = Catalog.Presets;
        if (!sets.ContainsKey(Collection.DefaultSet) || sets.Count > Collection.SetLimit
            || !sets.ContainsKey(Lesson.Band) || !sets.ContainsKey(Lesson.Rival)
            || Practice.Sets.Length == 0 || !Practice.Sets.All(sets.ContainsKey))
            throw new InvalidDataException("Unknown or missing band");
        if (!Practice.Rivals.ContainsKey(Practice.Autoplay) || !Practice.Rivals.ContainsKey(Practice.DefaultRival)
            || Practice.Rivals.Values.Any(r => r.Depth < 1 || r.Trials < 1) || Practice.Width < 1)
            throw new InvalidDataException("Invalid practice settings");
        foreach (string id in Lesson.Hands.SelectMany(row => row).Concat(Lesson.Next)
            .Concat(Lesson.RivalScript.Where(s => s.Action != LessonAction.Pass).Select(s => s.Card!)))
            if (!Catalog.Book.Cards.ContainsKey(id)) throw new InvalidDataException($"Unknown lesson card {id}");
        var book = Catalog.Book;
        foreach (var (id, card) in book.Cards.Concat(book.Rules.Leads).Concat(book.Rules.Talents))
        {
            if (!Display.Art.TryGetValue(id, out var design) || !Mix.Clips.ContainsKey(design.Sound))
                throw new InvalidDataException($"Missing design or sound for {id}");
            if (book.Cards.ContainsKey(id))
                Display.Art[id] = design with { Art = design.Art ?? id, Accent = design.Accent ?? Display.Accents[card.Genre] };
        }
    }
}
