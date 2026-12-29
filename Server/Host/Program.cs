using System.Diagnostics.Metrics;
using System.Text.Json;
using Encore.Matches;
using Encore.Shared;
using Encore.Server;

try
{
    if (args is ["--check-content", var directory])
    {
        var data = Catalog.Load(Path.GetFullPath(directory));
        Console.WriteLine($"CONTENT rules={data.Signature} cards={data.Book.Cards.Count}");
        return 0;
    }
    if (args is not (["--config", _] or ["--config", _, "--check"] or ["--config", _, "--new-identity", _, _]))
    {
        Console.Error.WriteLine("Usage: dotnet EncoreServer.dll --config server.json [--check | --new-identity TEMPLATE OUTPUT] | --check-content DATA");
        return 2;
    }
    string file = Path.GetFullPath(args[1]);
    string folder = Path.GetDirectoryName(file)!;
    var settings = JsonSerializer.Deserialize<ServerSettings>(File.ReadAllBytes(file), Data.Json)!;
    if (args is [_, _, "--new-identity", var template, var output])
    {
        settings.CreateIdentity(template, output);
        return 0;
    }
    settings.Validate();
    string root = Path.GetFullPath(settings.Data == "" ? "content" : settings.Data, folder);
    var source = new ContentSource(root, settings.Data == "" ? Path.Combine(AppContext.BaseDirectory, "data") : root);
    var (release, content) = source.Load();
    using var cert = settings.LoadCertificate(folder);
    string status = $"port={settings.Port} rules={content.Signature} "
        + $"tls={settings.Tls.ToString().ToLowerInvariant()} release={release.Revision}";
    if (args.Length == 3)
    {
        Console.WriteLine($"CHECK {status}");
        return 0;
    }
    using var meter = new Meter("Encore.Server");
    var lobby = new Lobby(settings.Matches, content, new GuestIdentity(), meter);
    var metrics = new ServerMetrics(meter);
    metrics.Observe(lobby);
    await using var app = new ConcertHost(settings, lobby, metrics).Create(cert, source);
    await app.StartAsync();
    Console.WriteLine($"READY {status}");
    await app.WaitForShutdownAsync();
    return 0;
}
catch (Exception error)
{
    Console.Error.WriteLine($"Startup or service failure: {error.Message}");
    return 1;
}
