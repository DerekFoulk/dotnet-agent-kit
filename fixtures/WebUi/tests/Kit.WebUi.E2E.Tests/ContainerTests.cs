using System.Net.NetworkInformation;
using DotNet.Testcontainers.Builders;
using DotNet.Testcontainers.Containers;
using Microsoft.Extensions.DependencyInjection;

namespace Kit.WebUi.E2E.Tests;

/// <summary>
/// A test that starts a container of its own, from a project that uses Playwright (GAP-047). The shared CI runs every
/// test project of such a solution inside the Playwright image (ADR-0061), so an app's Testcontainers tests for its
/// database run there too. This proves they can: Testcontainers reaches the runner's Docker through its socket, starts
/// its resource reaper (Ryuk) and the container, and finds the container's port itself, from the image's own network.
/// The image keeps that network apart from the runner's, which each container a test starts changes.
/// </summary>
public sealed class ContainerTests
{
    // Testcontainers' own sample image, pinned by tag and digest so Docker checks what it pulls: an HTTP server on 8080
    // whose /uuid answers with a new GUID.
    private const string Image = "testcontainers/helloworld:1.3.0@sha256:0583316c97e9ce0b4e2e5029c2c5efb4895e0cfdb412c69474ae38a7ab7815d6";
    private const ushort HttpPort = 8080;
    private const string UuidPath = "uuid";

    // GitHub Actions sets CI to true on every runner, and the image runner passes it into the container.
    private const string CiVariable = "CI";
    private const string CiValue = "true";
    private const string OnlyInCi = "It checks the network of the CI image the tests run in, so it runs only in CI.";

    [Fact]
    public async Task AContainerTheTestStartsAnswersOnItsMappedPort()
    {
        await using IContainer container = new ContainerBuilder(Image)
            .WithPortBinding(HttpPort, assignRandomHostPort: true)
            .WithWaitStrategy(Wait.ForUnixContainer().UntilHttpRequestIsSucceeded(request => request.ForPort(HttpPort)))
            .Build();
        await container.StartAsync(TestContext.Current.CancellationToken);
        await using ServiceProvider services = new ServiceCollection().AddHttpClient().BuildServiceProvider();
        using HttpClient client = services.GetRequiredService<IHttpClientFactory>().CreateClient();
        Uri uuid = new UriBuilder(Uri.UriSchemeHttp, container.Hostname, container.GetMappedPublicPort(HttpPort), UuidPath).Uri;

        string answer = await client.GetStringAsync(uuid, TestContext.Current.CancellationToken);

        Guid.TryParse(answer, out _).Should().BeTrue($"the container's /uuid answers with a GUID, not \"{answer}\"");
    }

    // The browser shares this process's network. When a test starts a container on that network, Docker adds an
    // interface for it, Chromium takes that for a network change and fails any request still connecting with
    // net::ERR_NETWORK_CHANGED: a page then loads without blazor.web.js, and the interactive page never becomes
    // interactive (CI runs 46246216616 and 46246404518). So the tests' containers must leave that network as it was.
    // It holds inside the Playwright image the shared CI runs the tests in (tools/Invoke-WithPlaywrightImage.ps1), so it
    // runs only in CI: run natively on a Linux machine with Docker Engine, the tests share the host's network, which a
    // container changes; with Docker Desktop, a container adds no interface there, so the test would check nothing.
    [Fact]
    public async Task StartingAContainerLeavesTheBrowsersNetworkInterfacesAsTheyWere()
    {
        Assert.SkipUnless(Environment.GetEnvironmentVariable(CiVariable) == CiValue, OnlyInCi);
        string[] before = InterfaceNames();
        await using IContainer container = new ContainerBuilder(Image)
            .WithPortBinding(HttpPort, assignRandomHostPort: true)
            .Build();

        await container.StartAsync(TestContext.Current.CancellationToken);

        InterfaceNames().Should().Equal(before, "a container a test starts mustn't change the network the browser is on");
    }

    private static string[] InterfaceNames() =>
        [.. NetworkInterface.GetAllNetworkInterfaces().Select(network => network.Name).Order(StringComparer.Ordinal)];
}
