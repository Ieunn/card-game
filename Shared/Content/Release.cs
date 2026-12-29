namespace Encore.Shared;

// A release directory is complete before its marker becomes visible.
public sealed record Release(string Revision)
{
    public string Resolve(string root)
    {
        if (Revision == "base") return root;
        if (Revision.Length == 0 || !char.IsAsciiLetterOrDigit(Revision[0])
            || Revision.Any(c => !char.IsAsciiLetterOrDigit(c) && c is not ('_' or '-' or '.')))
            throw new InvalidDataException("Invalid content directory");
        return Path.Combine(root, "releases", Revision);
    }

    public static Release Active(string root) => File.Exists(Path.Combine(root, "active.json"))
        ? Data.Load<Release>(root, "active") : new("base");
}
