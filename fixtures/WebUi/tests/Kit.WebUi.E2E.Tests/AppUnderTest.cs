using Microsoft.Playwright;

namespace Kit.WebUi.E2E.Tests;

/// <summary>
/// The running app, a headless Chromium and one page in a fresh browser context, for one test: each test starts its
/// own and disposes it, so no test sees another's cookies, storage or focus.
/// </summary>
internal sealed class AppUnderTest : IAsyncDisposable
{
    private readonly AppFactory _factory;
    private readonly IPlaywright _playwright;
    private readonly IBrowser _browser;
    private readonly IBrowserContext _context;

    private AppUnderTest(AppFactory factory, IPlaywright playwright, IBrowser browser, IBrowserContext context)
    {
        _factory = factory;
        Address = factory.ClientOptions.BaseAddress;
        _playwright = playwright;
        _browser = browser;
        _context = context;
    }

    /// <summary>Where the app listens, such as http://127.0.0.1:53124/.</summary>
    public Uri Address { get; }

    /// <summary>The context's one page, with the app's address as its base, so tests go to "/" or "checks".</summary>
    public IPage Page => _context.Pages[0];

    /// <summary>Diagnostic: what the browser saw.</summary>
    public System.Collections.Concurrent.ConcurrentQueue<string> Events { get; } = new();

    /// <summary>
    /// Opens a page of the app and checks it loaded: axe finds nothing wrong with an error page, so a test that only
    /// ran axe would pass on a broken app.
    /// </summary>
    public async Task OpenAsync(string path)
    {
        System.Collections.Concurrent.ConcurrentQueue<string> events = Events;
        System.Diagnostics.Stopwatch clock = System.Diagnostics.Stopwatch.StartNew();
        events.Enqueue($"0 open {Address}{path}");
        Page.Request += (_, r) => events.Enqueue($"{clock.ElapsedMilliseconds} request {r.Method} {r.Url}");
        Page.RequestFinished += (_, r) => events.Enqueue($"{clock.ElapsedMilliseconds} finished {r.Url} timing {System.Text.Json.JsonSerializer.Serialize(r.Timing)}");
        Page.RequestFailed += (_, r) => events.Enqueue($"{clock.ElapsedMilliseconds} FAILED {r.Url} {r.Failure} timing {System.Text.Json.JsonSerializer.Serialize(r.Timing)}");
        Page.Response += (_, r) =>
        {
            events.Enqueue($"{clock.ElapsedMilliseconds} response {r.Status} {r.Url} sw={r.FromServiceWorker} {string.Join(';', r.Headers.Select(h => h.Key + '=' + h.Value))}");
            _ = r.ServerAddrAsync().ContinueWith(t => events.Enqueue($"{clock.ElapsedMilliseconds} serveraddr {r.Url} {(t.IsCompletedSuccessfully ? t.GetAwaiter().GetResult()?.IpAddress + ":" + t.GetAwaiter().GetResult()?.Port : t.Exception?.GetBaseException().Message)}"), TaskScheduler.Default);
        };
        Page.Console += (_, m) => events.Enqueue($"{clock.ElapsedMilliseconds} console {m.Type}: {m.Text}");
        Page.PageError += (_, e) => events.Enqueue($"{clock.ElapsedMilliseconds} pageerror {e}");
        Page.Crash += (_, _) => events.Enqueue($"{clock.ElapsedMilliseconds} CRASH");
        Page.Load += (_, _) => events.Enqueue($"{clock.ElapsedMilliseconds} load");
        Page.DOMContentLoaded += (_, _) => events.Enqueue($"{clock.ElapsedMilliseconds} domcontentloaded");
        IResponse? response = await Page.GotoAsync(path);
        response.Should().NotBeNull();
        response!.Status.Should().Be(200, "{0} should load", path);
        if (!events.Any(e => e.Contains("response 200", StringComparison.Ordinal) && e.Contains("blazor.web", StringComparison.Ordinal)
            && e.Contains($"x-diag={Address.Port}/", StringComparison.Ordinal)))
        {
            string html = await Page.ContentAsync();
            string body = string.Empty;
            try
            {
                body = await response.TextAsync();
            }
            catch (PlaywrightException e)
            {
                body = "(no body: " + e.Message + ")";
            }

            string serverHeaders = string.Join(';', (await response.AllHeadersAsync()).Select(h => h.Key + '=' + h.Value));
            throw new InvalidOperationException(
                $"NOJS {Address}{path}\nEVENTS\n{string.Join('\n', events)}\nHEADERS {serverHeaders}\nDOM ({html.Length} chars)\n{html}\nBODY ({body.Length} chars)\n{body}");
        }
    }

    public static async Task<AppUnderTest> StartAsync()
    {
        AppFactory factory = new();
        IPlaywright? playwright = null;
        IBrowser? browser = null;
        try
        {
            factory.StartServer();
            playwright = await Playwright.CreateAsync();
            browser = await playwright.Chromium.LaunchAsync();
            IBrowserContext context = await browser.NewContextAsync(new BrowserNewContextOptions { BaseURL = factory.ClientOptions.BaseAddress.ToString() });
            await context.NewPageAsync();
            return new AppUnderTest(factory, playwright, browser, context);
        }
        catch
        {
            // Stops what already started when a later step fails, such as the app when Chromium isn't installed.
            if (browser is not null)
            {
                await browser.DisposeAsync();
            }

            playwright?.Dispose();
            await factory.DisposeAsync();
            throw;
        }
    }

    public async ValueTask DisposeAsync()
    {
        await _context.DisposeAsync();
        await _browser.DisposeAsync();
        _playwright.Dispose();
        await _factory.DisposeAsync();
    }
}
