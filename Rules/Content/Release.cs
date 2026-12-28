using System.Text.Json;

namespace Encore.Rules;

// Publish an immutable directory first, then atomically replace only active.json.
public sealed record Release(string Revision)
{
    public const string Marker = "active.json";
    public const string Base = "base";

    public string Resolve(string root)
    {
        if (Revision == Base) return root;
        if (Revision.Length is < 1 or > 64 || !char.IsAsciiLetterOrDigit(Revision[0])
            || !Revision.All(c => char.IsAsciiLetterOrDigit(c) || c is '-' or '_' or '.'))
            throw new InvalidDataException("Invalid content release name");
        return Path.Combine(root, "releases", Revision);
    }

    public static Release Active(string root)
    {
        string path = Path.Combine(root, Marker);
        return File.Exists(path) ? Data.Read<Release>(File.ReadAllText(path)) : new(Base);
    }
}
