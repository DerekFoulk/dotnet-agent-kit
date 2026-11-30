#pragma warning disable IDE1006, CA1849, xUnit1051
using System.Diagnostics;
using System.Globalization;
using System.Text;
using Microsoft.Playwright;

namespace Kit.WebUi.E2E.Tests;

// A diagnostic, never merged: how long the interactive page takes to become interactive in CI, beside the runner's
// pressure stall information (PSI) and this process's thread pool, sampled every 250 ms.
public sealed class DiagTests
{
    private static readonly string[] PressureFiles = ["/proc/pressure/cpu", "/proc/pressure/io", "/proc/pressure/memory"];

    [Fact]
    public async Task TimeToInteractiveUnderCiLoad()
    {
        Stopwatch clock = Stopwatch.StartNew();
        StringBuilder log = new();
        object gate = new();
        void Note(string line)
        {
            lock (gate)
            {
                log.Append(CultureInfo.InvariantCulture, $"{clock.ElapsedMilliseconds,6} {line}\n");
            }
        }

        using CancellationTokenSource stop = new();
        Task sampler = Task.Run(async () =>
        {
            Dictionary<string, long> last = [];
            while (!stop.IsCancellationRequested)
            {
                StringBuilder line = new("sample");
                foreach (string file in PressureFiles.Where(File.Exists))
                {
                    foreach (string row in File.ReadAllLines(file))
                    {
                        string key = Path.GetFileName(file) + "." + row.Split(' ')[0];
                        long total = long.Parse(row[(row.LastIndexOf('=') + 1)..], CultureInfo.InvariantCulture);
                        long delta = last.TryGetValue(key, out long before) ? total - before : 0;
                        last[key] = total;
                        line.Append(CultureInfo.InvariantCulture, $" {key}={delta / 1000}ms");
                    }
                }

                if (File.Exists("/proc/loadavg"))
                {
                    line.Append(" load=").Append(File.ReadAllText("/proc/loadavg").Split(' ')[0]);
                }

                line.Append(CultureInfo.InvariantCulture, $" pool={ThreadPool.ThreadCount} pending={ThreadPool.PendingWorkItemCount}");
                Note(line.ToString());
                await Task.Delay(250, CancellationToken.None);
            }
        });

        for (int run = 0; clock.Elapsed < TimeSpan.FromSeconds(45); run++)
        {
            await using AppUnderTest app = await AppUnderTest.StartAsync();
            app.Page.WebSocket += (_, socket) => Note($"run {run} websocket open");
            app.Page.Console += (_, message) => Note($"run {run} console {message.Type}: {message.Text}");
            Note($"run {run} started");
            await app.OpenAsync("interactive");
            long loaded = clock.ElapsedMilliseconds;
            Note($"run {run} loaded");
            await Assertions.Expect(app.Page.GetByRole(AriaRole.Button, new() { Name = "Add one" }))
                .ToBeEnabledAsync(new() { Timeout = 60_000 });
            Note($"run {run} interactive after {clock.ElapsedMilliseconds - loaded} ms");
        }

        await stop.CancelAsync();
        await sampler;
        Assert.Fail("DIAGNOSTIC\n" + log);
    }
}
