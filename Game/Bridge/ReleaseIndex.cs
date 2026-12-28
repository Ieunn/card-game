using System.Text.Json;
using Encore.Rules;
using Godot;

namespace Encore.Client;

public partial class ReleaseIndex : RefCounted
{
    public string Active(string root)
    {
        try { return Release.Active(root).Revision; }
        catch (Exception e) when (e is IOException or JsonException or UnauthorizedAccessException) { return ""; }
    }

    public string Folder(string root, string revision)
    {
        try { return new Release(revision).Resolve(root).Replace('\\', '/'); }
        catch (InvalidDataException) { return ""; }
    }
}
