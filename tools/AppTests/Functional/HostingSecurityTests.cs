using System.Net;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;

namespace Kit.AppTests.Functional;

/// <summary>
/// Microsoft's Kestrel production security checklist, the parts every app applies the same way (SEC-011): host
/// filtering, HSTS, no CORS unless an origin is named, a request body cap well under the 30 MB default, and no Server
/// header. The rate limit's settings are the app's own, so its own tests check it. Each test names the rules it checks
/// (ADR-0090 decision 13): host filtering and the Server header are SEC-021's, a must, so they fail; HSTS is SEC-027's,
/// a should, so it warns; and the CORS preflight and the 1 MB body cap are only proposal SEC-011's, so they're skipped.
/// </summary>
public sealed class HostingSecurityTests
{
    private const string AllowedHost = "kit-app.example";
    private const string OtherHost = "attacker.example";

    [Theory]
    [EachHost]
    [Trait("Rule", "SEC-021")]
    [Trait("Rule", "SEC-011")]
    public async Task ARequestForAnotherHostIsRejectedInProduction(string host)
    {
        using IAppUnderTest app = AppHost.Named(host).Start(Environments.Production);
        using HttpClient client = app.CreateClient(signedIn: true);
        using HttpRequestMessage request = new(HttpMethod.Get, AppHost.Named(host).Route);
        request.Headers.Host = OtherHost;

        using HttpResponseMessage response = await client.SendAsync(request, TestContext.Current.CancellationToken);

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest, "SEC-011: set AllowedHosts to the app's own host names in the configuration Production reads (appsettings.json or appsettings.Production.json), so host filtering rejects a request for any other host");
    }

    // UseHsts leaves localhost out, so the request names a host a deployment would allow.
    [Theory]
    [EachHost]
    [Trait("Rule", "SEC-027")]
    [Trait("Rule", "SEC-011")]
    public async Task AnHttpsResponseCarriesHstsInProduction(string host)
    {
        using IAppUnderTest app = AppHost.Named(host).Start(Environments.Production, new Dictionary<string, string> { ["AllowedHosts"] = AllowedHost });
        using HttpClient client = app.CreateClient(signedIn: true);
        using HttpRequestMessage request = new(HttpMethod.Get, new Uri($"https://{AllowedHost}{AppHost.Named(host).Route}"));

        using HttpResponseMessage response = await client.SendAsync(request, TestContext.Current.CancellationToken);

        response.Headers.Contains("Strict-Transport-Security").Should().BeTrue("SEC-011: call app.UseHsts() outside Development, so a browser keeps to HTTPS");
    }

    [Theory]
    [EachHost]
    [Trait("Rule", "SEC-011")]
    public async Task ACrossOriginPreflightGetsNoPermission(string host)
    {
        using IAppUnderTest app = AppHost.Named(host).Start(Environments.Production);
        using HttpClient client = app.CreateClient(signedIn: true);
        using HttpRequestMessage preflight = new(HttpMethod.Options, AppHost.Named(host).Route);
        preflight.Headers.Add("Origin", $"https://{OtherHost}");
        preflight.Headers.Add("Access-Control-Request-Method", "POST");

        using HttpResponseMessage response = await client.SendAsync(preflight, TestContext.Current.CancellationToken);

        response.Headers.Contains("Access-Control-Allow-Origin").Should().BeFalse("SEC-011: add CORS only with the origins the app trusts named, never one that allows any origin");
    }

    [Theory]
    [EachHost]
    [Trait("Rule", "SEC-021")]
    [Trait("Rule", "SEC-011")]
    public void KestrelSendsNoServerHeader(string host)
    {
        using IAppUnderTest app = AppHost.Named(host).Start(Environments.Production);

        KestrelServerOptions kestrel = app.Services.GetRequiredService<IOptions<KestrelServerOptions>>().Value;

        kestrel.AddServerHeader.Should().BeFalse("SEC-011: set AddServerHeader to false in ConfigureKestrel, so responses don't name the server");
    }

    [Theory]
    [EachHost]
    [Trait("Rule", "SEC-011")]
    public void KestrelCapsTheRequestBody(string host)
    {
        using IAppUnderTest app = AppHost.Named(host).Start(Environments.Production);

        KestrelServerOptions kestrel = app.Services.GetRequiredService<IOptions<KestrelServerOptions>>().Value;

        kestrel.Limits.MaxRequestBodySize.Should().BeLessThanOrEqualTo(1024 * 1024, "SEC-011: set Limits.MaxRequestBodySize to 1 MB or less in ConfigureKestrel, well under the 30 MB default");
    }
}
