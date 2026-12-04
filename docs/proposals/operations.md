---
topic: operations
proposals:
  - id: OPS-001
    statement: "Every ASP.NET Core app sends its logs, metrics and traces through OpenTelemetry, set up in one ServiceDefaults project, and exports them over OTLP when OTEL_EXPORTER_OTLP_ENDPOINT is set."
    why: "Structured telemetry with one ID following a request is how an app is diagnosed in production. Microsoft's observability page only calls the Aspire Service Defaults project probably the easiest way to configure OpenTelemetry for ASP.NET, and the OTLP export copies the aspire-servicedefaults template. The owner's go-ahead to start the service-defaults work (2026-11-08) and his blanket answer (2026-11-09) don't adopt a wording, so under his policy (ADR-0090 decision 17) it's a proposal; the sample's ServiceDefaults project and the shared TelemetryTests are unchanged."
    strength: must
    sources: ["ADR-0037", "https://learn.microsoft.com/dotnet/core/diagnostics/observability-with-otel, retrieved 2026-11-17"]
    origin:
      - part: "Every ASP.NET Core app sends its logs, metrics and traces through OpenTelemetry"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-009 (ADR-0037, PR 21)"
      - part: "Set up in one ServiceDefaults project"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-009 (ADR-0037, PR 21)"
      - part: "Exports over OTLP when OTEL_EXPORTER_OTLP_ENDPOINT is set, as the aspire-servicedefaults template does"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-009 (ADR-0037, PR 21)"
  - id: OPS-002
    statement: "Every ASP.NET Core app maps the pair of health checks OPS-010 describes as /health (readiness: every check, its database included) and /alive (liveness) in every environment, answering with the status word only; a Healthy answer is cached briefly, and a slow check is cut off with a 504."
    why: "Probes would restart a dead app and keep traffic from one that isn't ready, and details in the reply would tell an attacker what the app depends on (GAP-007). An agent took Aspire's default endpoints as the model and went further by mapping them in every environment, which OPS-017 says to protect if enabled outside Development. The owner accepted it only in a blanket answer (2026-11-09), so under his policy (ADR-0090 decision 17) it's a proposal. The readiness and liveness pair, and a liveness check that runs no other checks, are OPS-010's."
    strength: must
    sources: ["ADR-0037", "https://learn.microsoft.com/aspnet/core/host-and-deploy/health-checks?view=aspnetcore-10.0, retrieved 2026-11-17", "https://aspire.dev/fundamentals/health-checks/, retrieved 2026-11-17"]
    origin:
      - part: "/health runs every check, its database included, as Aspire's default endpoints do"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-007 (ADR-0037)"
      - part: "Both mapped in every environment"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-007 (ADR-0037)"
      - part: "The status word only; a Healthy answer cached briefly; a slow check cut off with a 504"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-007 (ADR-0037)"
  - id: OPS-005
    statement: "An app's shutdown timeout ends before the platform's grace period: 25 seconds where the platform allows 30, Kubernetes' default."
    why: "A container platform kills the process when its grace period ends, so work still running then is cut off mid-write. The number is an agent's, chosen when it built the rule (PR 89), with no words of the owner behind it, so under his policy (ADR-0090 decision 17) it's a proposal; the sample's service defaults still set 25 seconds. Shutting down gracefully on SIGTERM, within the host's shutdown timeout and on the stopping token, is OPS-009's and OPS-016's, and passing a cancellation token on is CS-027's."
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/core/extensions/generic-host#host-shutdown, retrieved 2026-11-17"]
    origin:
      - part: "The shutdown timeout ends before the platform's grace period: 25 seconds where it allows 30"
        by: agent
        proposed: "2026-11-15, PR 89"
  - id: OPS-006
    statement: "An app's settings are validated when it starts (ValidateDataAnnotations or a validator, and ValidateOnStart), so bad configuration stops it at startup instead of failing requests later."
    why: "A setting read lazily fails on the first request that needs it, in production; validating at startup would make a bad deployment fail its health check before it takes traffic. Microsoft's options page only says you can configure validation to occur at startup, and the owner accepted it only in a batch answer to the rules audit (2026-11-13), so under his policy (ADR-0090 decision 17) it's a proposal. Using the Options pattern for complex configuration is ASP-002's."
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/core/extensions/options#options-validation, retrieved 2026-11-17"]
    origin:
      - part: "Validated when the app starts (ValidateDataAnnotations or a validator, and ValidateOnStart), so bad configuration stops it at startup"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the operations and supply-chain rules audit"
  - id: OPS-011
    statement: "Every log call in an app, not only the high-performance scenarios OPS-007 names, goes through a generated, LoggerMessage-based method, not a logger extension method such as LogInformation."
    why: "There would be no hot path to find later. The owner accepted it only in a batch answer to the rules audit (2026-11-13), so under his policy (ADR-0090 decision 17) it's a proposal; CA1848 is still on, as configuration. Source-generated logging for high-performance scenarios is OPS-007's."
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/core/extensions/logging/high-performance-logging, retrieved 2026-11-17"]
    origin:
      - part: "Every log call, not only high-performance ones, goes through a generated LoggerMessage method (CA1848)"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the operations and supply-chain rules audit"
  - id: OPS-018
    statement: "Every HttpClient gets the standard resilience handler (timeouts, retries with backoff, circuit breaker) from the ServiceDefaults project, retrying only safe methods. An app that needs cookies, and so keeps a long-lived HttpClient for each cookie container (OPS-008), builds it over a SocketsHttpHandler wrapped in a ResilienceHandler, as the HttpClient guidelines page shows, decided by an ADR that also lifts the constructor ban there (CRF-010)."
    why: "A call to another service without a timeout can hang a request forever, and a retry without backoff can overload a service that is already struggling (GAP-007); Microsoft's resilience page warns that retrying every method could be undesirable or even harmful. These parts were OPS-003's: the owner accepted them only in blanket answers (2026-11-09, 2026-11-16), so under his policy (ADR-0090 decision 17) they're a proposal; the sample's service defaults and the shared ResilienceTests are unchanged."
    strength: must
    sources: ["ADR-0037", "https://learn.microsoft.com/dotnet/core/resilience/http-resilience, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/fundamentals/networking/http/httpclient-guidelines, retrieved 2026-11-17"]
    origin:
      - part: "The standard resilience handler from the ServiceDefaults project on every client"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-007 (ADR-0037)"
      - part: "Retry only safe methods"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, GAP-007 (ADR-0037)"
      - part: "The cookie case's client over a SocketsHttpHandler, wrapped in a ResilienceHandler, by an ADR that lifts the constructor ban there"
        by: agent
        proposed: "2026-11-15, kit session 90a76337, the .NET best-practices audit (F3)"
---

# Operations proposals

Agents' proposals for `docs/standards/operations.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
