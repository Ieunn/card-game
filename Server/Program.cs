using Encore.Rules;
using Encore.Server;

try
{
    if (args is ["--check-content", var directory])
    {
        var data = Content.Load(Path.GetFullPath(directory));
        Console.WriteLine($"CONTENT rules={data.Book.Signature} cards={data.Book.Cards.Count}");
        return 0;
    }
    if (args is not ["--config", _] && args is not ["--config", _, "--check"])
    {
        Console.Error.WriteLine("Usage: dotnet EncoreServer.dll --config server.json [--check] | --check-content DATA");
        return 2;
    }
    string file = Path.GetFullPath(args[1]);
    string folder = Path.GetDirectoryName(file)!;
    var settings = Data.Read<ServerSettings>(File.ReadAllText(file));
    settings.Validate();
    string root = Path.GetFullPath(settings.Data == "" ? "content" : settings.Data, folder);
    if (settings.Data != "" && !Directory.Exists(root)) throw new DirectoryNotFoundException(root);
    var source = new ContentSource(root, Path.Combine(AppContext.BaseDirectory, "data"));
    var (release, content) = source.Load();
    using var cert = settings.LoadCertificate(folder);
    string status = $"port={settings.Port} protocol={Wire.Protocol} rules={content.Book.Signature} "
        + $"tls={settings.Tls.ToString().ToLowerInvariant()} release={release.Revision}";
    if (args.Length == 3)
    {
        Console.WriteLine($"CHECK {status}");
        return 0;
    }
    var lobby = new Lobby(settings, content, new GuestIdentity());
    var clock = new RoomClock(lobby, settings, source, root);
    await using var app = new ConcertHost(settings, lobby).Create(cert);
    await app.StartAsync();
    var ticking = clock.Run(app.Lifetime.ApplicationStopping);
    Console.WriteLine($"READY {status}");
    var stopping = app.WaitForShutdownAsync();
    await Task.WhenAny(stopping, ticking);
    if (ticking.IsFaulted) app.Lifetime.StopApplication();
    await Task.WhenAll(stopping, ticking);
    return 0;
}
catch (Exception error)
{
    Console.Error.WriteLine($"Startup or service failure: {error.Message}");
    return 1;
}
