# ADR-0105: Target the latest stable .NET, LTS or not

- **Status:** Accepted
- **Date:** 2026-12-12

## Context

ADR-0005 made the current LTS release the kit's target (.NET 10) and asked for an ADR naming the feature needed before any move to a standard-term (STS) release. SUP-005, the owner's rule, says to use the latest stable version of C# and .NET. The two disagree whenever an STS release is current, as .NET 11 has been since 2026-11-10. The LTS part of ADR-0005 was an agent's: its context reads the owner's sentence of 2026-11-01 about LTS as a target, but that sentence described the SDK on his machine, which is why the part was kept since 2026-11-29 as proposal ARC-022 rather than as his rule.

On 2026-12-04 the owner settled it: "we should support the latest .NET regardless of LTS or not", and "Yes, target .NET 11".

Microsoft Learn's "Releases and support for .NET" says STS releases are supported for 24 months and LTS releases for at least three years. It advises a service that is updated regularly to "use the latest release, whether LTS or STS", and an LTS release for a client app shipped to consumers who can't upgrade often. It also says to use the latest SDK, even an STS one. .NET 11 (STS) and .NET 10 (LTS) both reach end of support on 2028-11-14, so moving to .NET 11 now shortens no support window.

## Options

### Option 1: The latest stable .NET, LTS or STS

- **Trade-offs:** The kit and every app get each release's features, analyzers and fixes the year it ships. Each November brings a major upgrade, which the kit makes once and apps take through the kit's sync. A consumer client app (MAUI) that can't ship often gets an STS runtime with a shorter window than an LTS one would give.
- **Reversibility:** Easy for the kit, which goes back by superseding this one. An app can't stay on an older .NET and keep taking the kit's syncs, since the shared tests and tools a sync brings target the kit's .NET; one that must stays on the kit release before the move.
- **Risk:** Medium. A major upgrade every year can break builds, as .NET 11's new overloads and C# 15 did here through CA1307 and IDE0028, and it changes framework behavior an app may rely on, such as the OpenAPI document's version. CI catches each break in the upgrade's PR, some only in checks that aren't required, such as the benchmarks here, so the PR reads every run before it merges.

### Option 2: The current LTS, with an ADR for each STS move (ADR-0005)

- **Trade-offs:** A longer support window per release and an upgrade every two years, but the kit falls a release behind every other year, which contradicts SUP-005 and the owner's 2026-12-04 decision.
- **Reversibility:** Easy.
- **Risk:** Low for stability; the owner has said it's the wrong default.

## Recommendation

Option 1: it is the owner's decision, it matches SUP-005, and Microsoft Learn recommends the latest release for regularly updated services.

## Decision

Accepted as recommended (owner, 2026-12-04: "we should support the latest .NET regardless of LTS or not"; "Yes, target .NET 11"). This supersedes ADR-0005.

## Consequences

- Every project in the kit, the sample, `fixtures/WebUi`, `tools/CodeShape` and the test fixtures targets `net11.0`. `tools/tests/BuildConfig.Tests.ps1` fails if an SDK-style project doesn't target the .NET of the SDK `global.json` pins (among its others, for a multi-target one), so the target and the SDK move together; SUP-005's enforcement names it.
- `global.json` pins SDK 11.0.101 exactly, with `rollForward: disable` (ADR-0104). The move from 10.0.405 is a major: 11.0.100 is past the 14-day cooldown `.github/dependabot.yml` gives an SDK major (Dependabot proposed it in PR 122 on 2026-11-24). 11.0.101 is its patch from the security release of 2026-12-08, whose runtime 11.0.1 fixes CVE-2026-128145 (GHSA-jhxf-6qff-p2jg lists runtime 11.0.0) and 23 other CVEs. Security updates don't wait for the cooldown, and the owner chose on 2026-12-10 that SDK patches skip it (ADR-0104's decision; issue 188 makes that the config).
- The Microsoft packages with no advisory at 11.0.0 move to 11.0.0, published 2026-11-10 and past the 14-day major cooldown: JwtBearer, OpenApi, EF Core's SqlServer and Design, the EF Core health check, Mvc.Testing, and the `dotnet-ef` tool. Their 11.0.1, of 2026-12-08, is inside the 7-day cooldown, so Dependabot proposes it later. `Microsoft.Extensions.Http.Resilience` moves to 11.0.1, of 2026-11-21; 11.1.0 is inside the cooldown.
- `Microsoft.Bcl.Cryptography` stays pinned as a safety net and moves from 10.0.16 to 11.0.1: on `net11.0`, JwtBearer's `Microsoft.IdentityModel.Tokens` still asks for 10.0.2, and without the pin NuGet's audit fails the restore (NU1903, measured 2026-12-12). The advisory covers 11.0.0 too.
- On `net11.0` the shared framework provides `System.Diagnostics.DiagnosticSource` 11.0, so the SDK prunes the package OpenTelemetry brings in, and no lock file lists it (issue 183).
- Stryker moves from 5.1.0 to 5.2.0, of 2026-11-29 (a minor, past its cooldown), which bundles Roslyn 5.12.0, so the mutants compile with the C# 15 the kit's code now uses; 5.1.0 bundles Roslyn 5.9.0, from before .NET 11 shipped. A tool built for an older .NET runs on a newer runtime only if it opts in: earlier versions than the ones pinned do, Stryker 5.0.0 (`rollForwardOnNoCandidateFx: 2`) and `dotnet-ef` 10.0.14 (`rollForward: Major`), as their runtime configs in the NuGet cache show. The versions this PR pins are proved by its CI, which runs Stryker 5.2.0 (mutation), CycloneDX (the SBOM step) and `dotnet-ef` 11.0.0 (the performance job's migrations) on SDK 11.0.101.
- New findings the build fails on (STY-004): CA1307 flags `string.LastIndexOf(char)` and `string.EndsWith(char)`, since .NET 11 adds overloads of them that take a `StringComparison`, and IDE0028 suggests C# 15's collection expression arguments (`[with(comparer)]`). The kit's code takes both fixes. .NET 11's `latest-all` also turns on CA1517, CA1876, CA1877, CA2026, CA2027 and CA2028, which find nothing in the kit; CA1516 stays off (`.globalconfig`).
- ASP.NET Core 11 writes an OpenAPI 3.2 document by default, with no trailing slash on the server URL and its responses in a fixed order, so the sample's contract snapshot changes; a client tool that can't read 3.2 sets `OpenApiVersion` back. Its exception handler keeps a `BadHttpRequestException`'s status by itself, so the sample's `StatusCodeSelector` is gone, and `MalformedInputIsAClientErrorProblemInDevelopmentToo` still passes. `UseKestrel(port)` still races the app in .NET 11 (the fix, dotnet/aspnetcore#70520, is for .NET 12), so `fixtures/WebUi` keeps its `LoopbackAddressFilter`.
- BenchmarkDotNet 0.15.8, its latest stable release, doesn't know .NET 11: its default toolchain, which builds each benchmark into a process of its own, throws before any runs. As a labelled safety net, the kit's tests/Directory.Build.props gives every benchmarks project BenchmarkDotNet's `[InProcess]` for the whole assembly, so benchmarks run in the benchmarks process, without that isolation; the sample's stays within its budget. The attribute adds a job rather than changing others, so a job a benchmark class declares, or `--job` on the command line, still runs out of process and fails the same way; such a run adds `--inProcess`. Issue 200 goes back to out-of-process runs once a stable release knows the target .NET (CRF-002).
- EF Core 11 needs no change in the sample: Microsoft.Data.SqlClient 7 moves Entra ID sign-in into `Microsoft.Data.SqlClient.Extensions.Azure`, which an app that signs in to SQL Server that way adds; the default compatibility level is now 160 (SQL Server 2022), and the sample runs SQL Server 2025, while an app on SQL Server 2019 or older sets `UseCompatibilityLevel`; and new migrations' class names carry the migration ID with underscores, which CA1707 doesn't see, since `.editorconfig` marks migrations generated. The integration tests' pending model changes check passes.
- Apps get .NET 11 through the kit's sync, which brings `global.json`; their own projects move on the sync PR, by hand (README, "Keep an app current"), so the change is marked breaking. The kit's shared tests, which a sync compiles into the app's test projects, now use .NET 11's char overloads, so the sync PR builds only once the app's projects target `net11.0`. The kit supports apps on the .NET it targets, not on two at once: SUP-005 asks apps for the latest stable .NET too, and two targets would take a second build of every shared test and a gate to keep it true, which no app has asked for (CRF-004). A consumer client app that wants an LTS runtime, as Microsoft advises for one that can't upgrade often, stays on the kit release before the move and gives up the kit's later updates. Issue 198 has the sync's report say so.
- The rules cite Microsoft Learn's .NET 10 page versions (`?view=aspnetcore-10.0`, `?view=net-maui-10.0`), which ADR-0082 ties to the kit's version; issue 197 moves them to the 11.0 versions and checks each quote again.
- Proposal ARC-022 loses the part the owner dropped (the LTS target and an ADR for an STS one); it keeps the ADRs for Blazor Hybrid and microservices. SUP-005's `why` and origin record his words.
- .NET 11 reaches end of support on 2028-11-14. .NET 12 (LTS) is due in November 2027, and the kit moves to it then, through the same kind of PR.
- What gets harder: a major upgrade every year, for the kit and for each app.

## Pillars affected

Reliability: each release's fixes arrive the year they ship, and the target and the SDK can't drift apart. Security: runtime 11.0.1 fixes the CVEs 11.0.0 carries, and every release's new analyzers run on the code. Operational excellence: a yearly major upgrade, made once in the kit; .NET 11's end of support matches .NET 10's. Performance efficiency: each release's runtime improvements arrive a year sooner. Cost optimization: none.

## Sources

- owner, 2026-12-04 (kit session local_35834b75)
- https://learn.microsoft.com/dotnet/core/releases-and-support, retrieved 2026-12-12
- https://builds.dotnet.microsoft.com/dotnet/release-metadata/11.0/releases.json (11.0.1, SDK 11.0.101, a security release of 2026-12-08), retrieved 2026-12-12
- https://learn.microsoft.com/dotnet/core/install/upgrade#package-lock-files, retrieved 2026-12-10
- https://github.com/advisories/GHSA-jhxf-6qff-p2jg (CVE-2026-128145), retrieved 2026-12-12
- https://learn.microsoft.com/aspnet/core/breaking-changes/11/overview?view=aspnetcore-11.0, retrieved 2026-12-12
- https://learn.microsoft.com/ef/core/what-is-new/ef-core-11.0/breaking-changes, retrieved 2026-12-12
- https://github.com/dotnet/aspnetcore/pull/70520 (milestone 12.0-preview1), retrieved 2026-12-12
