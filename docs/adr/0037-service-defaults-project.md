# ADR-0037: Give each ASP.NET Core app a ServiceDefaults project, after Microsoft's Aspire template

- **Status:** Accepted
- **Date:** 2026-11-08

## Context

The quality scorecard lists two gaps here (ADR-0034):
- **GAP-007:** apps get no health checks or HTTP resilience from the kit;
- **GAP-009:** no OpenTelemetry defaults for logs, metrics and traces.

Plans already have to cover reliability and observability (ARC-006), but nothing sets either up.

Microsoft's ".NET observability with OpenTelemetry" guide calls the Aspire ServiceDefaults project "probably the easiest way to configure OTel for ASP.NET projects", even when the rest of Aspire isn't used. Its `dotnet new aspire-servicedefaults` template sets up:
- OpenTelemetry, with OTLP export when `OTEL_EXPORTER_OTLP_ENDPOINT` is set;
- `/health` and `/alive` endpoints;
- the standard resilience handler on every `HttpClient`;
- service discovery.

The kit gives apps no starter projects (ADR-0032), so the reference implementation lives in the kit's sample app. This ADR was decided in auto mode (ADR-0035).

## Options

### Option 1: A ServiceDefaults project per app, adapted from Microsoft's template

The sample gets `Bookmarks.ServiceDefaults`, and the API calls `AddServiceDefaults()` and `MapDefaultEndpoints()`. The kit changes the template in three ways:
- **No service discovery:** the sample calls no other service. Outside Aspire it would still resolve endpoints from configuration, so an app that calls other services can add it back.
- **Health endpoints in every environment:** the template maps them only in Development, but production probes need them. For endpoints exposed outside Development, Microsoft's Aspire health-check page recommends host filtering and/or authorization, and says request timeouts and output caching "may be advantageous" against abuse. So a Healthy reply is cached for 10 seconds, a check that takes over 5 seconds is cut off with an empty 504, and the reply is the status word only, never the checks' details (reviews 1 and 2 of PR 21). Output caching stores only 200 responses, so while the app is Unhealthy every probe still runs the checks.
- **Retries only for safe methods:** the standard handler retries every method by default. Microsoft's resilience page warns that this can be harmful, so the kit turns retries off for POST, PUT, PATCH and DELETE (`DisableForUnsafeHttpMethods`), and a payment can't be sent twice (review 1 of PR 21).
- **The kit's code style:** explicit types, null checks, comments.

Each dependency registers its own readiness check where it's set up. The sample's Infrastructure, for example, adds `AddDbContextCheck` for its database.

- **Trade-offs:** it's Microsoft's recommended pattern, so agents and people meet it in the docs and in other repos. It keeps all the setup in one project. The packages are Microsoft's and OpenTelemetry's own. Every web app gets one more project, about 80 lines.
- **Reversibility:** easy. It's one project and two calls.
- **Risk:** low. The functional tests check every default the kit sets: the endpoints, their cache, and the timeout with a deliberately slow check, the database and live checks, the trace filter, OTLP export when it's configured, the resilience handler, and that a failed POST isn't retried.

### Option 2: Put the setup in each app's API project

- **Trade-offs:** one project fewer. But a second host, such as a worker, would copy the setup, and it would mix with the app's own startup code.
- **Reversibility:** easy.
- **Risk:** low, but it drifts once there are two hosts.

### Option 3: Leave it to each plan (ARC-006 as it is)

- **Trade-offs:** nothing to maintain. But every app solves it again, or doesn't, which is the gap.
- **Reversibility:** easy.
- **Risk:** medium: production apps without probes or telemetry.

## Recommendation

Option 1: it's Microsoft's documented pattern, and the sample proves it with tests.

## Decision

Accepted, in auto mode (ADR-0035). The packages are the ones the template and Microsoft's health-check, OpenTelemetry and resilience docs name. The owner can reverse it, as with any merged change.

## Consequences

- **The sample** gets `sample/src/Bookmarks.ServiceDefaults`. Its packages join the "Sample app" group in `Directory.Packages.props`, so a new app's copy doesn't get them (ADR-0032; changed by the update of 2026-11-29 below):
  - `Microsoft.Extensions.Http.Resilience` 10.11.0;
  - `Microsoft.Extensions.Diagnostics.HealthChecks.EntityFrameworkCore` 10.0.14;
  - `OpenTelemetry.Extensions.Hosting` and `OpenTelemetry.Exporter.OpenTelemetryProtocol` 1.20.1;
  - the OpenTelemetry instrumentation packages for ASP.NET Core and HTTP (1.20.2) and the runtime (1.20.1).
- **Three rules, proposed** in `docs/standards/operations.md`:
  - OPS-001: OpenTelemetry through one ServiceDefaults project;
  - OPS-002: `/health` and `/alive`;
  - OPS-003: resilience on every `HttpClient`.
  - **Update (2026-11-09):** the owner accepted all three.

  An app with a web project follows the sample.
- **GAP-007 and GAP-009 are closed** in the scorecard. GAP-008, safe database migrations, stays open.
- **Tests:** `ServiceDefaultsTests` in the sample's FunctionalTests checks (**update, 2026-11-10:** split by concern into `HealthEndpointTests`, `TelemetryTests` and `ResilienceTests`, with `ServiceDefaultsTests` keeping the argument guards, since one class coupled to more types than CA1506 allows; ADR-0043):
  - both endpoints, and the database check;
  - the status-only reply in Production;
  - the OpenTelemetry providers;
  - a start with an OTLP endpoint set;
  - the resilience handler.
- **Retries:** they're on for safe methods only. A client that needs other resilience settings calls `RemoveAllResilienceHandlers()` before adding its own. Adding a second handler on top would keep the default one's retries. That method is experimental in Microsoft.Extensions.Http.Resilience 10.11.0 (diagnostic `EXTEXP0001`), so the call needs that diagnostic suppressed, with a reason in the code.
- **Security:** the health endpoints are anonymous, reply with the status word only, and are cached and time-boxed. An app that wants them reachable only from its platform's probes adds authorization (`RequireAuthorization`) or a network rule. ASP.NET Core's health-check page warns that host-based filters such as `RequireHost` can be spoofed, so they're never enough on their own. With authorization, `UseCors`, `UseAuthentication` and `UseAuthorization` must come before `MapDefaultEndpoints`, because output caching has to run after them (Microsoft's output-caching page); the method's own comment says so.
- **Update (2026-11-29, test drive of kit commit 4848524): every app gets the project's template and packages.** The kit's shared host checks, which an app's FunctionalTests compile (ADR-0081), test the app's ServiceDefaults project, but the app had neither the project's code nor its packages' versions, so its FunctionalTests didn't build. Now:
  - the six packages the project references (Resilience and the five OpenTelemetry packages) sit in a "Service defaults" group in `Directory.Packages.props`, which every app keeps; the database's health-check package stays in the "Sample app" group;
  - the export ships the sample's project, its `.csproj` and `ServiceDefaultsExtensions.cs`, as `.kit/templates/ServiceDefaults/` in every app, the same files (CRF-003, `tools/tests/Export-KitApp.Tests.ps1` checks it). The code's namespace is `Microsoft.Extensions.Hosting`, as Microsoft's template has it, so it needs no renaming;
  - an app with a web project makes its own `src/<Name>.ServiceDefaults` from that template as one of its first projects: it copies the two files and names the `.csproj` `<Name>.ServiceDefaults.csproj`. The export writes no project itself: an app starts with none (ADR-0032). The fresh web-api app CI exports (ADR-0095) gets these packages from the export, no longer from the "Sample app" group its probe adds back.

  **Known limit, not a gap:** once an app has made `src/<Name>.ServiceDefaults`, that copy is the app's, as a project made from Microsoft's template is. The kit sync keeps `.kit/templates/ServiceDefaults` current but never changes the app's project, so a later kit change to the service defaults reaches an app only when someone applies it to the app's copy. It isn't silent: the kit sync PR's diff of `.kit/templates/ServiceDefaults` shows what changed, and when the change comes with shared host checks that test it, the app's FunctionalTests fail on that PR until the app's copy has it.
- **Not checked:** the exported telemetry itself isn't asserted, which would need a test collector. (**Update, 2026-11-10:** `TelemetryTests` now sees a trace reach the exporter's documented `OtlpTraceExporter` HttpClient when an endpoint is set, and nothing without one; the payload itself still isn't checked.) Nor is `/health` turning Unhealthy when the database can't be reached: an in-memory SQLite database can't be made unreachable from a test.

## Pillars affected

- **Reliability:** readiness and liveness probes, plus timeouts, retries and a circuit breaker on every outbound call.
- **Operational Excellence:** logs, metrics and traces through one standard.
- **Security:** status-only health replies.
- **Performance Efficiency:** health checks aren't traced, and the resilience handler adds little overhead.
- **Cost Optimization:** no new service; the OTLP export goes wherever the app is pointed.

## Sources

- https://learn.microsoft.com/en-us/dotnet/core/diagnostics/observability-with-otel, retrieved 2026-11-08
- https://learn.microsoft.com/en-us/aspnet/core/host-and-deploy/health-checks, retrieved 2026-11-08
- https://learn.microsoft.com/en-us/dotnet/core/resilience/http-resilience, retrieved 2026-11-08
- https://aspire.dev/fundamentals/health-checks/, retrieved 2026-11-08 (the cache and timeout settings follow its example; microsoft/aspire.dev, MIT, THIRD-PARTY-NOTICES.md)
- https://learn.microsoft.com/en-us/aspnet/core/performance/caching/output, retrieved 2026-11-08
- https://github.com/microsoft/aspire/blob/569ddf47bac85516bef73fa838d4558fe08f3f0c/src/Aspire.ProjectTemplates/templates/aspire-servicedefaults/Extensions.cs, retrieved 2026-11-08 (MIT; THIRD-PARTY-NOTICES.md)
