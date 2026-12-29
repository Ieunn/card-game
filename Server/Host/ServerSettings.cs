using System.Net;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using Encore.Matches;

namespace Encore.Server;

internal sealed record ServerSettings(string Bind, int Port, bool Tls, string Path, string Key, string Certificate,
    string Data, int MaxClients, int SilenceSeconds, int TickMs, int ReloadMs, int SendQueue, int PacketBurst,
    int PacketsPerSecond, int HelloSeconds, int PacketBytes, int CloseSeconds, MatchSettings Matches)
{
    public void Validate()
    {
        if (!Tls && !IPAddress.IsLoopback(IPAddress.Parse(Bind)))
            throw new InvalidDataException("Plain WebSocket requires a loopback address");
    }

    // The public template defines the DNS names used by both test clients and a fresh installation.
    public void CreateIdentity(string template, string folder)
    {
        using var model = X509Certificate2.CreateFromPem(File.ReadAllText(template));
        using var key = RSA.Create(3072);
        var request = new CertificateRequest(model.SubjectName, key, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
        foreach (var extension in model.Extensions)
            if (extension is X509SubjectAlternativeNameExtension or X509EnhancedKeyUsageExtension)
                request.CertificateExtensions.Add(extension);
        request.CertificateExtensions.Add(new X509BasicConstraintsExtension(false, false, 0, true));
        var today = DateTimeOffset.UtcNow;
        using var cert = request.CreateSelfSigned(today.AddDays(-1), today.AddYears(1));

        Directory.CreateDirectory(folder);
        var options = new FileStreamOptions { Mode = FileMode.CreateNew, Access = FileAccess.Write };
        if (!OperatingSystem.IsWindows()) options.UnixCreateMode = UnixFileMode.UserRead | UnixFileMode.UserWrite;
        using (var file = new StreamWriter(System.IO.Path.Combine(folder, Key), options))
            file.WriteLine(key.ExportRSAPrivateKeyPem());
        using var trust = new StreamWriter(System.IO.Path.Combine(folder, Certificate), new FileStreamOptions
            { Mode = FileMode.CreateNew, Access = FileAccess.Write });
        trust.WriteLine(cert.ExportCertificatePem());
    }

    public X509Certificate2? LoadCertificate(string folder)
    {
        if (!Tls) return null;
        var credentials = Environment.GetEnvironmentVariable("CREDENTIALS_DIRECTORY") ?? folder;
        using var pem = X509Certificate2.CreateFromPemFile(
            System.IO.Path.Combine(folder, Certificate), System.IO.Path.Combine(credentials, Key));
        if (pem.NotAfter.ToUniversalTime() <= DateTime.UtcNow ||
            pem.NotBefore.ToUniversalTime() > DateTime.UtcNow)
            throw new InvalidDataException("Check the server certificate and its validity period");
        // Schannel needs the key attached through the platform certificate store on Windows.
        return OperatingSystem.IsWindows()
            ? X509CertificateLoader.LoadPkcs12(pem.Export(X509ContentType.Pkcs12), null)
            : new X509Certificate2(pem);
    }
}
