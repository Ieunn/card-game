using Encore.Shared;

namespace Encore.Server;

internal sealed class ContentSource(string root, string installed)
{
    public DateTime Modified => File.GetLastWriteTimeUtc(Path.Combine(root, "active.json"));

    public (Release, Catalog) Load()
    {
        var release = Release.Active(root);
        return (release, Catalog.Load(release.Revision == "base" ? installed : release.Resolve(root)));
    }
}
