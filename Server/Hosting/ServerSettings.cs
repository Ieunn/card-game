using System.Net;
using System.Security.Cryptography.X509Certificates;
using Encore.Rules;

namespace Encore.Server;

internal sealed record ServerSettings
{
    public required string Bind { get; init; }
    public required int Port { get; init; }
    public bool Tls { get; init; } = true;
    public string Path { get; init; } = "/concert";
    public string Key { get; init; } = "private.key";
    public string Certificate { get; init; } = "server.crt";
    public string Data { get; init; } = "";
    public int MaxClients { get; init; } = 192;
    public int MaxRooms { get; init; } = 128;
    public int QueueSeconds { get; init; } = 180;
    public int OpeningSeconds { get; init; } = 32;
    public int TurnSeconds { get; init; } = 70;
    public int ReconnectSeconds { get; init; } = 55;
    public int SilenceSeconds { get; init; } = 23;
    public int MatchSeconds { get; init; } = 1800;
    public int ResultSeconds { get; init; } = 75;
    public int Strikes { get; init; } = 2;
    public int MoveLimit { get; init; } = 480;
    public int TickMs { get; init; } = 100;
    public int SendQueue { get; init; } = 12;
    public int PacketBurst { get; init; } = 20;
    public int PacketsPerSecond { get; init; } = 8;
    public int HelloSeconds { get; init; } = 8;

    public void Validate()
    {
        if (!IPAddress.TryParse(Bind, out var ip) || Port is < 1 or > 65535 ||
            !Path.StartsWith('/') || Path.Contains('?') || Path.Contains('#'))
            throw new InvalidDataException("Invalid server endpoint");
        if (!Tls && !IPAddress.IsLoopback(ip))
            throw new InvalidDataException("Plain WebSocket requires a loopback address");
        int[] limits = [MaxClients, MaxRooms, QueueSeconds, OpeningSeconds, TurnSeconds, ReconnectSeconds,
            SilenceSeconds, MatchSeconds, ResultSeconds, Strikes, MoveLimit, PacketBurst, PacketsPerSecond, HelloSeconds];
        if (limits.Any(x => x is < 1 or > 65535) || MaxClients < 2 || TickMs is < 10 or > 1000
            || SendQueue is < 2 or > 128 || MoveLimit > 1024)
            throw new InvalidDataException("Invalid room or connection limit");
    }

    public X509Certificate2? LoadCertificate(string folder)
    {
        if (!Tls) return null;
        var credentials = Environment.GetEnvironmentVariable("CREDENTIALS_DIRECTORY") ?? folder;
        using var pem = X509Certificate2.CreateFromPemFile(
            System.IO.Path.Combine(folder, Certificate), System.IO.Path.Combine(credentials, Key));
        if (!pem.HasPrivateKey || pem.NotAfter.ToUniversalTime() <= DateTime.UtcNow ||
            pem.NotBefore.ToUniversalTime() > DateTime.UtcNow)
            throw new InvalidDataException("Check the server certificate and its validity period");
        // Schannel needs the key attached through the platform certificate store on Windows.
        return OperatingSystem.IsWindows()
            ? X509CertificateLoader.LoadPkcs12(pem.Export(X509ContentType.Pkcs12), null)
            : new X509Certificate2(pem);
    }
}
