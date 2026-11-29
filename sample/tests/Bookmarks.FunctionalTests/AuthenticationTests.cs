using System.Net;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.Extensions.DependencyInjection;

namespace Bookmarks.FunctionalTests;

/// <summary>
/// Who may call the API: only a caller with a valid access token (SEC-008, SEC-017, ADR-0048). The kit's shared
/// TokenTests send an unsigned token, a changed one and one signed with another key; these send no token, and the tokens
/// only the sample's key can sign, to every bookmarks endpoint.
/// </summary>
public sealed class AuthenticationTests : IDisposable
{
    private readonly ApiHost _host = new();

    public static TheoryData<string, string?> RejectedTokens() => new()
    {
        { "no token", null },
        { "an expired token", TestTokens.For(expiresIn: TimeSpan.FromHours(-1)) },
        { "a token from another issuer", TestTokens.For(issuer: "https://login.other.test/") },
        { "a token for another API", TestTokens.For(audience: "api://another-api") },
    };

    [Theory]
    [MemberData(nameof(RejectedTokens))]
    [Trait("Rule", "SEC-008")]
    [Trait("Rule", "SEC-018")]
    [Trait("Rule", "SEC-017")]
    [Trait("Rule", "API-002")]
    public async Task EveryBookmarksEndpointAnswersACallerWithoutAValidTokenWith401(string caller, string? token)
    {
        using HttpClient client = _host.CreateClient(token);
        using HttpResponseMessage list = await client.GetAsync(new Uri("/bookmarks", UriKind.Relative), TestContext.Current.CancellationToken);
        using HttpResponseMessage get = await client.GetAsync(new Uri($"/bookmarks/{Guid.NewGuid()}", UriKind.Relative), TestContext.Current.CancellationToken);
        using StringContent body = new("""{"url":"https://example.com/a","title":"A"}""", System.Text.Encoding.UTF8, "application/json");
        using HttpResponseMessage create = await client.PostAsync(new Uri("/bookmarks", UriKind.Relative), body, TestContext.Current.CancellationToken);

        foreach (HttpResponseMessage response in new[] { list, get, create })
        {
            response.StatusCode.Should().Be(HttpStatusCode.Unauthorized, $"{caller} is no signed-in user ({response.RequestMessage!.Method} {response.RequestMessage.RequestUri})");
            response.Headers.WwwAuthenticate.Should().Contain(header => header.Scheme == "Bearer", "a 401 tells the client which scheme to use");
            (response.Content.Headers.ContentType?.MediaType).Should().Be("application/problem+json", "a 401 is Problem Details too (API-002)");
        }
    }

    [Fact]
    public async Task AValidTokenGetsThrough()
    {
        using HttpResponseMessage response = await _host.Client.GetAsync(new Uri("/bookmarks", UriKind.Relative), TestContext.Current.CancellationToken);

        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task AFailureWhileSigningInIsAProblemWithoutItsDetails()
    {
        // Review 1: UseAuthentication runs inside the exception handler, so a sign-in that throws (say the provider's
        // metadata can't be fetched) is still a Problem Details 500 that hides why (API-002). WebApplication would add
        // authentication by itself without the call, but ahead of the exception handler, where this is a bare 500.
        const string Secret = "metadata from login.example.test unreachable";
        using ApiHost production = new("Production", services: services => services.PostConfigure<JwtBearerOptions>(
            JwtBearerDefaults.AuthenticationScheme,
            options => options.Events = new JwtBearerEvents { OnMessageReceived = _ => throw new InvalidOperationException(Secret) }));

        using HttpResponseMessage response = await production.Client.GetAsync(new Uri("/bookmarks", UriKind.Relative), TestContext.Current.CancellationToken);

        response.StatusCode.Should().Be(HttpStatusCode.InternalServerError);
        (response.Content.Headers.ContentType?.MediaType).Should().Be("application/problem+json");
        (await response.Content.ReadAsStringAsync(TestContext.Current.CancellationToken)).Should().NotContain(Secret);
    }

    public void Dispose() => _host.Dispose();
}
