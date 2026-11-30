using Microsoft.Extensions.Hosting;

namespace Bookmarks.FunctionalTests;

/// <summary>
/// The service defaults' entry points (OPS-007 and OPS-010, and proposals OPS-001, OPS-002 and OPS-018, ADR-0037). What they set up is tested by concern:
/// <see cref="HealthEndpointTests"/>, and the kit's shared HealthTests, TelemetryTests and ResilienceTests
/// (tools/AppTests/Functional).
/// </summary>
public sealed class ServiceDefaultsTests
{
    [Fact]
    public void TheServiceDefaultsRejectAMissingBuilderOrAppByName()
    {
        // Mutation testing (PR 23): without the guards, a null failed later with a NullReferenceException.
        ((Action)(() => ServiceDefaultsExtensions.AddServiceDefaults<IHostApplicationBuilder>(null!)))
            .Should().Throw<ArgumentNullException>().WithParameterName("builder");
        ((Action)(() => ServiceDefaultsExtensions.ConfigureOpenTelemetry<IHostApplicationBuilder>(null!)))
            .Should().Throw<ArgumentNullException>().WithParameterName("builder");
        ((Action)(() => ServiceDefaultsExtensions.MapDefaultEndpoints(null!)))
            .Should().Throw<ArgumentNullException>().WithParameterName("app");
    }
}
