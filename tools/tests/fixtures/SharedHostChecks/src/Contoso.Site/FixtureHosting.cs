/// <summary>
/// The hosting settings the Pester test changes, one at a time, so a kit SEC-011 check the site's defaults pass fails
/// it: KIT_FIXTURE_NO_SERVER_HEADER turns the Server header off, so the Kestrel check reaches the request body cap, and
/// KIT_FIXTURE_ANY_ORIGIN adds a CORS policy that allows any origin.
/// </summary>
internal static class FixtureHosting
{
    private static bool NoServerHeader => Environment.GetEnvironmentVariable("KIT_FIXTURE_NO_SERVER_HEADER") == "true";

    private static bool AnyOrigin => Environment.GetEnvironmentVariable("KIT_FIXTURE_ANY_ORIGIN") == "true";

    /// <summary>Changes the builder's hosting settings as the environment asks.</summary>
    public static void Configure(WebApplicationBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        if (NoServerHeader)
        {
            builder.WebHost.ConfigureKestrel(kestrel => kestrel.AddServerHeader = false);
        }

        if (AnyOrigin)
        {
            builder.Services.AddCors(cors => cors.AddDefaultPolicy(policy => policy.AllowAnyOrigin().AllowAnyMethod()));
        }
    }

    /// <summary>Adds the CORS middleware when the environment asks for its policy.</summary>
    public static void Use(WebApplication app)
    {
        ArgumentNullException.ThrowIfNull(app);
        if (AnyOrigin)
        {
            app.UseCors();
        }
    }
}
