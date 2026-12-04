using System.Reflection;
using Microsoft.Extensions.DependencyInjection;

namespace Kit.AppTests.Functional;

/// <summary>
/// The app's hosts, which the kit's host checks start (GAP-037, ADR-0081). This part is the kit's (tools/AppTests in
/// the kit, .kit/tools/AppTests in an app). The app's FunctionalTests project lists its hosts in its own part, each
/// started with its test database and sign-in, so the project doesn't build until it says how. Every check runs once
/// for each host, through <see cref="EachHostAttribute"/>.
/// </summary>
internal static partial class AppHost
{
    /// <summary>The reason the API's own checks give when they skip.</summary>
    public const string NoHttpApi = "The host serves no HTTP API (HostUnderTest.ServesHttpApi), so the API's checks (API-002, API-003, SEC-008, SEC-013) don't apply.";

    /// <summary>The reason the checks that need a signed-in user give when they skip.</summary>
    public const string NoSignIn =
        "The host signs nobody in (HostUnderTest.SignsUsersIn), so the checks of a signed-in user's token (SEC-008) don't apply.";

    /// <summary>The reason the check that a host signs nobody in gives when it skips.</summary>
    public const string UsersSignIn = "The host signs users in (HostUnderTest.SignsUsersIn), so the token checks run instead.";

    /// <summary>The reason the checks of SEC-017's fallback policy give when they skip.</summary>
    public const string MostEndpointsArePublic =
        "Most of the host's endpoints are public (HostUnderTest.MostEndpointsRequireSignIn), so SEC-017's fallback policy doesn't apply.";

    /// <summary>Gets the app's hosts, such as its API and a web UI beside it, each with a name of its own.</summary>
    public static partial IReadOnlyList<HostUnderTest> Hosts { get; }

    /// <summary>The host with this name, as a test's row names it.</summary>
    public static HostUnderTest Named(string name) => Hosts.Single(host => host.Name == name);
}

/// <summary>One of the app's hosts, as its part of <see cref="AppHost"/> starts it.</summary>
internal abstract class HostUnderTest
{
    /// <summary>Gets the host's name, such as its project's, which each test's row shows.</summary>
    public abstract string Name { get; }

    /// <summary>Gets the route patterns that allow anonymous callers (SEC-017), as each endpoint's RoutePattern.RawText.</summary>
    public abstract IReadOnlyCollection<string> AnonymousRoutes { get; }

    /// <summary>
    /// Gets a route of one of the host's own endpoints that its client may GET, which the hosting checks send their
    /// requests to (SEC-011): a route with no endpoint would pass a CORS check whatever the host's endpoints allow. In a
    /// host that serves an HTTP API and signs users in (<see cref="SignsUsersIn"/>), it's one that needs a signed-in
    /// user, which the token checks send their tokens to (SEC-008).
    /// </summary>
    public abstract string Route { get; }

    /// <summary>
    /// Gets whether the host serves an HTTP API. The API's own checks skip when it doesn't, as in a Blazor web app with
    /// no API of its own.
    /// </summary>
    public abstract bool ServesHttpApi { get; }

    /// <summary>
    /// Gets whether the host signs users in at all. The checks that need a signed-in user, SEC-008's token checks, skip
    /// when it doesn't, as in a public website or a public read-only API.
    /// </summary>
    public abstract bool SignsUsersIn { get; }

    /// <summary>
    /// Gets whether most or all of the host's endpoints require a signed-in user, which is when SEC-017 asks for a
    /// fallback authorization policy. The checks of it skip when it's false, as in a public website.
    /// </summary>
    public abstract bool MostEndpointsRequireSignIn { get; }

    /// <summary>
    /// Gets the assemblies of the types the host's endpoints may accept and return (SEC-013), such as its Contracts
    /// project's, besides .NET's own. A host that serves no HTTP API has none.
    /// </summary>
    public abstract IReadOnlyCollection<Assembly> ContractAssemblies { get; }

    /// <summary>
    /// Starts the host in memory in an environment, with these settings, and these services added after its own.
    /// The host turns on ValidateScopes and ValidateOnBuild, in every environment (CRF-013), and is built and started
    /// before this returns, so a registration the container refuses fails here: for a WebApplicationFactory, which
    /// builds the host only when it's first used, create a client or read its Services in Start. The caller disposes it.
    /// </summary>
    public abstract IAppUnderTest Start(string environment, IReadOnlyDictionary<string, string> settings, Action<IServiceCollection> services);

    /// <summary>Starts the host in an environment, as it is.</summary>
    public IAppUnderTest Start(string environment) => Start(environment, new Dictionary<string, string>(), _ => { });

    /// <summary>Starts the host in an environment with these services added after its own.</summary>
    public IAppUnderTest Start(string environment, Action<IServiceCollection> services) =>
        Start(environment, new Dictionary<string, string>(), services);

    /// <summary>Starts the host in an environment with these settings.</summary>
    public IAppUnderTest Start(string environment, IReadOnlyDictionary<string, string> settings) => Start(environment, settings, _ => { });
}

/// <summary>A host, started by <see cref="HostUnderTest"/>.</summary>
internal interface IAppUnderTest : IDisposable
{
    /// <summary>Gets the running host's services.</summary>
    IServiceProvider Services { get; }

    /// <summary>
    /// A client of the in-memory host, signed in as a user or anonymous. A host that signs nobody in
    /// (<see cref="HostUnderTest.SignsUsersIn"/>) gives an anonymous client either way. The caller disposes it.
    /// </summary>
    HttpClient CreateClient(bool signedIn);
}
