using System.Net;
using System.Security.Cryptography.X509Certificates;

namespace Encore.Server;

internal sealed class ConcertHost(ServerSettings settings, Lobby lobby)
{
    readonly SemaphoreSlim _slots = new(settings.MaxClients, settings.MaxClients);

    public WebApplication Create(X509Certificate2? cert)
    {
        var builder = WebApplication.CreateSlimBuilder(new WebApplicationOptions
        {
            ContentRootPath = AppContext.BaseDirectory
        });
        builder.Logging.ClearProviders();
        builder.WebHost.ConfigureKestrel(options =>
        {
            options.AddServerHeader = false;
            options.Limits.MaxConcurrentConnections = settings.MaxClients;
            options.Limits.MaxConcurrentUpgradedConnections = settings.MaxClients;
            options.Limits.RequestHeadersTimeout = TimeSpan.FromSeconds(settings.HelloSeconds);
            options.Listen(IPAddress.Parse(settings.Bind), settings.Port, endpoint =>
            {
                if (cert != null) endpoint.UseHttps(cert);
            });
        });
        var app = builder.Build();
        app.UseWebSockets();
        app.Run(ctx => Handle(ctx, app.Lifetime.ApplicationStopping));
        return app;
    }

    async Task Handle(HttpContext http, CancellationToken stop)
    {
        if (!http.Request.Path.Equals(new PathString(settings.Path)) || !http.WebSockets.IsWebSocketRequest)
        {
            http.Response.StatusCode = StatusCodes.Status404NotFound;
            return;
        }
        if (!_slots.Wait(0))
        {
            http.Response.StatusCode = StatusCodes.Status503ServiceUnavailable;
            return;
        }
        try
        {
            using var cancellation = CancellationTokenSource.CreateLinkedTokenSource(stop, http.RequestAborted);
            using var socket = await http.WebSockets.AcceptWebSocketAsync();
            await new Connection(socket, settings, lobby).Run(cancellation.Token);
        }
        catch (OperationCanceledException) { }
        catch (Exception error)
        {
            Console.Error.WriteLine($"Connection closed ({error.GetType().Name})");
        }
        finally { _slots.Release(); }
    }
}
