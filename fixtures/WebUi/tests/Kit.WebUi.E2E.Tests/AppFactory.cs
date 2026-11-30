using Kit.AppTests.Hosting;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;

namespace Kit.WebUi.E2E.Tests;

/// <summary>
/// Hosts the fixture app on Kestrel, so a real browser can reach it, on 127.0.0.1 and a port the operating system
/// picks (LoopbackAddressFilter says how). It sets the app's content root itself, the nearest src/Kit.WebUi above the
/// tests (the kit's ProjectFolder, ADR-0095), for the reason the sample's ApiFactory gives: under Stryker.NET the
/// factory's own lookup finds a folder that doesn't exist (ADR-0039).
/// </summary>
internal class AppFactory : WebApplicationFactory<Program>
{
    public AppFactory() => UseKestrel();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        builder.UseContentRoot(ProjectFolder.Find(AppContext.BaseDirectory, typeof(Program).Assembly.GetName().Name!));
        builder.ConfigureServices(services =>
            services.AddSingleton<IStartupFilter>(provider => new LoopbackAddressFilter(provider.GetRequiredService<IServer>())));
        builder.ConfigureServices(services => services.AddSingleton<IStartupFilter>(new DiagHeaders()));
        builder.ConfigureLogging(logging => Microsoft.Extensions.Logging.FilterLoggingBuilderExtensions.AddFilter(logging, "Microsoft.AspNetCore.Server.Kestrel", Microsoft.Extensions.Logging.LogLevel.Debug));
    }

    // Diagnostic: every response names the port and connection that served it.
    private sealed class DiagHeaders : IStartupFilter
    {
        public Action<Microsoft.AspNetCore.Builder.IApplicationBuilder> Configure(Action<Microsoft.AspNetCore.Builder.IApplicationBuilder> next) => app =>
        {
            Microsoft.AspNetCore.Builder.UseExtensions.Use(app, async (Microsoft.AspNetCore.Http.HttpContext context, Func<Task> following) =>
            {
                context.Response.Headers["X-Diag"] = $"{context.Connection.LocalPort}/{context.Connection.Id}/{context.Connection.RemotePort}";
                await following();
            });
            next(app);
        };
    }
}
