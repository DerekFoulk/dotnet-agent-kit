---
# The quality scorecard (ADR-0034). Each area says what a "perfect" .NET app looks like there, where that comes
# from, which kit rules cover it, and what's still missing. tools/Test-Scorecard.ps1 checks it against
# docs/standards and writes the table below; run it with -Update after changing a rule or an area.
areas:
  - id: architecture
    name: Architecture
    perfect: "Clear boundaries with dependencies pointing inward, code grouped by feature, boundaries enforced by tests rather than convention, and every significant choice recorded with its alternatives."
    sources:
      - "https://learn.microsoft.com/en-us/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures, retrieved 2026-11-07"
      - "ADR-0008"
    rules: [ARC-001, ARC-002, ARC-020, ARC-003, ARC-004, ARC-007, ARC-008, ARC-018, ARC-010, ARC-011, ARC-012, ARC-013, ARC-021, CRF-006, CRF-018, CRF-017, CRF-007, DAT-001, DAT-002, API-008, ARC-014, ARC-016, ARC-017, ASP-012, BLZ-001, BLZ-007, BLZ-024, BLZ-026, HST-005, MAU-015, MAU-001]
    gaps:
      - id: GAP-039
        gap: "ARC-008 says assemblies marked pure use no randomness, file or network access except through injected abstractions, but nothing says how an assembly is marked pure, and no ban list holds the APIs it may not call (Random, File, the network classes and the rest), so that part of the rule has no check. A BannedSymbols file that only pure assemblies add, proved by a fixture, would make it a gate (rules audit, 2026-11-12). The clock is done: BannedSymbols.txt bans reading it directly in every project (.NET best-practices pass, 2026-11-16). Closed by ADR-0080: a project sets PureAssembly in its .csproj, Directory.Build.props then adds BannedSymbols.Pure.txt (randomness, file, network, environment and process access), each family has a failing fixture in tools/tests/BuildConfig.Tests.ps1, and the sample's Bookmarks.Domain is marked pure."
        status: closed
      - id: GAP-001
        gap: "No architecture rules for MAUI and desktop apps yet: ARC-001 covers web apps only. Closed by ADR-0059: ARC-010 and ARC-011 (proposed), a UI build job on Windows and macOS in the shared .NET CI, and the coverage gate's exemption for UI projects."
        status: closed
      - id: GAP-026
        gap: "Nightly mutation testing (mutation.reusable.yml) and the Dependabot lock-file refresh (dependabot-lockfiles.reusable.yml, which apps call too) run on Linux against the whole solution, so they can't build one with MAUI or desktop projects; they need the solution filter the .NET CI uses, or a Windows runner for the lock files (ADR-0059)."
        status: proposed
        needs: "a CI change"
      - id: GAP-028
        gap: "No MAUI sample or fixture runs the shared CI's Windows and macOS jobs, so they're proven only when the first MAUI app does: the iOS compile on Windows without a Mac, the macOS runner's default Xcode, the runners' Android SDK, and the checks that move to Windows (code shape, duplicate code with PMD's batch launcher, the SBOM) are untested (ADR-0059)."
        status: proposed
        needs: "a MAUI workload on the owner's machine to make the fixture's lock files, and a CI change"
      - id: GAP-031
        gap: "The new-app intake (ADR-0058) treats a MAUI app like a web app: its hosting card offers only web hosts, with no app-store distribution or its prices, and its UI and functional test kinds default to browser and WebApplicationFactory tools, which don't test a MAUI app (ADR-0059)."
        status: proposed
      - id: GAP-048
        gap: "No rulesets yet for the app types ADR-0084 lists as not supported: WPF, Windows Forms, WinUI 3, Blazor Hybrid, Razor Pages and MVC, and workers and console apps. Their Microsoft Learn pages are inventoried in docs/inventory/, marked as not a supported type yet, and the rules first written for them were removed from docs/standards. Each type needs its rules sourced from its inventory pages (the source-a-rule skill), its own ruleset ADR and an entry in docs/standards/app-types.yml. The owner, 2026-11-18: \"We want to be sure to author the rules for the 'unsupported' app types in the future. Please don't let us forget that!\""
        status: proposed
        needs: "per type: rules sourced from its docs/inventory pages, a ruleset ADR and an app-types.yml entry"
  - id: craft
    name: Craft
    perfect: "Code built on the fundamentals (SOLID, DRY, KISS, YAGNI, separation of concerns, acyclic dependencies), within metric limits a tool enforces, using every library only through its documented API; every defect fixed at its root, and no known-worse design left unnamed."
    sources:
      - "owner, 2026-11-08"
      - "https://learn.microsoft.com/en-us/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-10"
      - "ADR-0043"
      - "ADR-0050"
    rules: [CRF-001, CRF-002, CRF-003, CRF-015, CRF-004, CRF-005, CRF-016, CRF-006, CRF-018, CRF-017, CRF-007, CRF-008, CRF-009, CRF-010, CRF-019, CRF-011, CRF-012, CRF-013, CRF-020, CRF-014, CRF-021]
    gaps:
      - id: GAP-019
        gap: "No tool checks nesting depth, statements per method, file length or class cohesion (LCOM4); CRF-008 leaves them to the reviewer agent. Closed by ADR-0050: tools/Test-CodeShape.ps1 runs the kit's Kit.CodeShape tool in dotnet-ci.reusable.yml, and CRF-011 (proposed) states them as limits; ADR-0071 adds members per type and public types per file."
        status: closed
      - id: GAP-022
        gap: "An app can't run the code shape check (CRF-011, ADR-0050) or the duplicate code check (CRF-003, ADR-0051) on its own machine: both need the kit's Kit.CodeShape source, which isn't in .kit/tools, and the duplicate check needs Java and PMD too, so they run only in the app's CI and a breach shows up on the pull request. Closed by ADR-0078: the export puts Test-CodeShape.ps1, Test-Duplication.ps1 and Kit.CodeShape's source in .kit/tools, with the kit's own build files in .kit, so the tool builds there as it does from the kit's download in CI; the app's AGENTS.md lists both checks, and Java and PMD stay the developer's own install."
        status: closed
        needs: "the check shipped as a .NET tool the app restores, or its source exported with the kit's files"
      - id: GAP-020
        gap: "No tool finds duplicated code, so DRY (CRF-003) rests on the reviewer agent. Closed by ADR-0051: tools/Test-Duplication.ps1 runs PMD's CPD over hand-written C# in dotnet-ci.reusable.yml; whether a repeat is knowledge stays the reviewer's call."
        status: closed
  - id: proportion
    name: Proportion
    perfect: "The smallest design that meets today's requirements: no layer, pattern, package or project the app doesn't need yet. Over-engineering is a defect too."
    sources:
      - "owner, 2026-11-06"
      - "https://martinfowler.com/bliki/Yagni.html, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures, retrieved 2026-11-11"
      - "https://learn.microsoft.com/en-us/azure/well-architected/reliability/simplify, retrieved 2026-11-11"
    rules: [CRF-004, ARC-009, ARC-019]
    gaps:
      - id: GAP-002
        gap: "No rule says how much structure a small app should get, so an agent can build every layer for a tiny app. Closed by ADR-0052: ARC-009 sizes an app's modules, projects and patterns to its requirements, and the shared .NET CI runs Test-EmptyProjects.ps1, which reports a C# project with no code of its own, or one that keeps the class library template's empty Class1: a failure, since ARC-009 is a must (owner, 2026-11-25; ADR-0089, ADR-0090)."
        status: closed
  - id: code
    name: Code
    perfect: "Idiomatic C# that follows Microsoft's conventions, with nullable on, every analyzer on and no warnings; async code that passes cancellation tokens on to the methods it calls."
    sources:
      - "https://learn.microsoft.com/en-us/dotnet/csharp/fundamentals/coding-style/coding-conventions, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/overview, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/quality-rules/ca2016, retrieved 2026-11-07"
      - "ADR-0009"
    rules: [STY-002, STY-019, STY-003, STY-004, STY-005, STY-013, STY-007, STY-014, STY-008, STY-018, STY-009, STY-010, STY-016, STY-011, STY-017, STY-012, CRF-008, CRF-010, CRF-019, ASP-001, ASP-016, BLZ-002, BLZ-003, BLZ-006, CS-002, CS-003, CS-004, CS-005, CS-006, CS-007, CS-008, CS-009, CS-010, CS-011, CS-014, CS-015, CS-016, CS-017, CS-018, CS-019, CS-020, CS-021, CS-025]
    gaps:
      - id: GAP-021
        gap: "CA1014 (mark assemblies CLS-compliant), a rule latest-all leaves off, is still off, though STY-003 says every rule is on. Declaring CLS compliance makes the compiler check it, and the sample then breaks it in 48 places; whether apps should declare it is a decision of its own. Microsoft's code analysis overview (https://learn.microsoft.com/en-us/dotnet/fundamentals/code-analysis/overview) says the eleven rules it lists as left off by latest-all, CA1014 among them, might be deprecated in a future version. Closed by ADR-0049, which found the 48 counted each diagnostic twice (24 places then, 32 by the time it was decided): CA1014 is on, and Directory.Build.props declares every assembly not CLS-compliant, as Microsoft's CA1014 page advises for an assembly that isn't meant to be; a library published for other .NET languages declares CLSCompliant(true) instead."
        status: closed
        needs: "an ADR, and a change to every project or a recorded opt-out"
      - id: GAP-045
        gap: "Two async defects have no check: a Task dropped in a method that isn't async (CS4014 looks only inside async methods, CA2012 only at ValueTask), and a Task used in a using statement, which disposes the task instead of awaiting it. The threading analyzers' VSTHRD110 and VSTHRD107 catch them, but they're off, since the owner chose VSTHRD100 and VSTHRD101 only (ADR-0076; .NET best-practices and C# passes, reviews of 2026-11-16). Closed by the owner's choice (2026-11-16) and ADR-0076's update: both are on, each with a failing fixture, and STY-011 names them; VSTHRD107 checks only the using statement, so code review checks a using declaration over a Task."
        status: closed
        needs: "the owner's choice to turn VSTHRD107 and VSTHRD110 on, each with a failing fixture"
  - id: tests
    name: Tests
    perfect: "Test-first; fast unit tests, integration tests against a real database, API tests in memory, plus contract, browser and accessibility tests; mutation testing that proves the tests catch bugs; deterministic tests, with no sleeps or real clocks."
    sources:
      - "https://learn.microsoft.com/en-us/dotnet/core/testing/unit-testing-best-practices, retrieved 2026-11-07"
      - "ADR-0003"
      - "ADR-0018"
    rules: [TST-001, TST-002, TST-003, TST-004, TST-005, TST-006, TST-007, TST-010, TST-011, TST-013, GIT-005, DAT-005, DAT-012, DAT-024, TST-012]
    gaps:
      - id: GAP-003
        gap: "Mutation testing (Stryker, TST-004's 85% score) isn't run yet; it's planned as a nightly job after v0.1. Closed by ADR-0039: a shared nightly Stryker.NET workflow for the kit and every app, failing below 85%."
        status: closed
        needs: "a dotnet tool (Stryker) and a CI change"
      - id: GAP-004
        gap: "Browser and accessibility tests (Playwright with axe) aren't set up for apps with a UI. Closed by ADR-0061: an app's E2E.Tests project hosts its web UI with WebApplicationFactory on Kestrel and runs axe's WCAG 2.2 A and AA rules on every page with Playwright (UI-002, proposed); the shared .NET CI installs Playwright's Chromium with tools/Install-PlaywrightBrowser.ps1 before the tests, only where a project uses Playwright; the kit's fixtures/WebUi proves it in the kit's own CI."
        status: closed
        needs: "packages and a CI change"
      - id: GAP-025
        gap: "The sample app still uses SQLite with EnsureCreated, so nothing proves DAT-002 (migrations) or DAT-005 (tests on the production engine) end to end: it should move to SQL Server with EF Core migrations, and test with Testcontainers. Initialize-DevMachine.ps1 should then report whether Docker is running, which local tests will need. Closed by ADR-0098: the sample runs on SQL Server with EF Core migrations and a HasPendingModelChanges test; its integration and functional tests run on SQL Server in a container (Testcontainers.MsSql), skipped locally without Docker and failed in CI; the load test applies the migrations first; and Initialize-DevMachine.ps1 reports whether Docker is running."
        status: closed
        needs: "packages (EF Core SQL Server, Testcontainers.MsSql), Docker for local tests"
      - id: GAP-037
        gap: "Some rules are gated only by the kit's sample, so in an app they're advisory: parts a shared check could still take on, with a hook in the app's part of AppHost. The OpenAPI document's checks: API-002's declared errors as Problem Details, API-003's snapshot and SEC-013's schemas. SEC-008's token rejections that need no app key, and its bearer scheme in the document. A second host, such as a web UI beside an API, which the host checks don't start. Narrowed by ADR-0081's update of 2026-11-16: the architecture tests (part 1) and tools/AppTests/Functional's host checks, compiled into every *.FunctionalTests project, gate ARC-001, ARC-003, CRF-006, CRF-007, CRF-021 (CRF-014 on that date, before the owner's tightening of it moved to CRF-021), SEC-013's endpoint part, API-002, API-003, CRF-013, OPS-001, OPS-002, OPS-003, OPS-005, SEC-011 and SEC-017 in apps. The app's own behavior (API-004, API-006, API-007, SEC-009, SEC-010, OPS-006), SEC-011's rate limit and /health's database check stay with the app's own tests by design; TST-003 is GAP-027's and UI-001 is UI-002's. Closed by ADR-0081's update of 2026-11-25: the app's part of AppHost lists every host (an API, a web UI beside it), and each shared check runs once for each; for each host that serves an HTTP API, OpenApiTests compares the document with Contract/<host>/openapi-v1.json (API-003), OpenApiDocumentTests checks its declared errors are Problem Details (API-002) and its Bearer scheme on every protected operation (SEC-008), ContractTypeTests checks every endpoint's types are Contracts types or .NET's own (SEC-013), and TokenTests sends no token, an unsigned one, a changed one and one signed with a new key, made from the host's own token, and expects a 401 Problem (SEC-008). Tokens only the app's key can sign (expired, another issuer or audience) stay with the app's own tests by design."
        status: closed
      - id: GAP-027
        gap: "No check enforces TST-003's test matrix in an app: a production project without its test projects goes unnoticed until review. TST-003's enforcement plans the check; it waits for ARC-009 (ADR-0052), which settles which projects an app has, to be accepted. Closed by ADR-0099 (2026-11-28), after ARC-009's acceptance (owner, 2026-11-25): tools/Test-TestMatrix.ps1, which dotnet-ci.reusable.yml runs for the kit and every app, reads each production project's part from its name's last segment, as the shared architecture tests do, and a web UI from its own Razor files, and fails when the solution lacks the test projects that part needs: <name>.Tests for a .Domain, an .Application and a project of no part; a *.FunctionalTests for an .Application, .Api, .Presentation, .Contracts or .ServiceDefaults; a *.IntegrationTests for an .Infrastructure; a *.E2E.Tests for a web UI; and a *.Architecture.Tests for a solution with layers. An Aspire .AppHost needs none of its own. A web UI host's FunctionalTests is GAP-052's."
        status: closed
      - id: GAP-052
        gap: "TST-003's test matrix check (ADR-0099) doesn't require a FunctionalTests project for a web UI host, though the brief's matrix asks for one per host and the shared host checks run on a web UI host too (ADR-0081's update of 2026-11-25): the kit's blazor reference app, fixtures/WebUi, which the blazor fresh-app job uses as its probe, has none, so a blazor-only app's host checks (OPS-001, OPS-002, OPS-003, OPS-005, SEC-011, API-002, CRF-013) don't run. The shared host checks skip the token checks for a host that signs nobody in since PR 153 (AppHost's SignsUsersIn), which is what a fixture FunctionalTests project needed."
        status: proposed
        needs: "a FunctionalTests project for fixtures/WebUi's host, unblocked by PR 153; then a change to tools/Test-TestMatrix.ps1 that requires one for a web UI host"
      - id: GAP-047
        gap: "When a project uses Playwright, the shared CI runs every test project inside the Playwright image (ADR-0061's update of 2026-11-16), so an app with a web UI and a database (Testcontainers by default, DAT-002) runs its Testcontainers tests there. The container shares the runner's Docker socket and network and sets TESTCONTAINERS_HOST_OVERRIDE=localhost, but no kit test starts a container inside the image, so nothing proves it works. Closed by ADR-0061's second update of 2026-11-16: the web UI fixture's E2E project, which uses Playwright, has ContainerTests, which starts Testcontainers' helloworld image, pinned by tag and digest, and reads its port through IHttpClientFactory; CI runs it inside the Playwright image, so it proves the socket, the resource reaper and the localhost override there."
        status: closed
      - id: GAP-049
        gap: "No check proves the kit's output: CI should generate a fresh app of each supported type from the kit (Export-KitApp, no GitHub repo), build it, and run every gate, its secret scan included (a quote the kit skips only by a `.gitleaksignore` fingerprint would still fail an app's scan, ADR-0024), so a kit change that would produce an app failing its own rules fails the kit's CI first. Narrowed by ADR-0095: the kit's CI exports a fresh web-api app and a fresh blazor app with tools/New-FreshApp.ps1, each with the kit's own reference app of its type as its probe (the sample, and the web UI fixture), and runs an app's three required checks on each through the shared workflows' app-bundle input; the jobs aren't required, but a red one blocks a merge. Open for the maui leg: it needs the Windows and macOS jobs proven first (GAP-028), and the owner put MAUI after the practice run."
        status: proposed
        needs: "the maui leg: a MAUI probe and its fresh-app jobs on Windows and macOS, after GAP-028"
  - id: security
    name: Security
    perfect: "A threat model for anything touching data or sign-in; authentication and authorization by default; validated input; no secrets in code; dependencies, code and history all scanned."
    sources:
      - "https://asvs.owasp.org/, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/azure/well-architected/security/, retrieved 2026-11-07"
    rules: [SEC-001, SEC-016, SEC-002, SEC-003, SEC-004, SEC-005, SEC-006, SEC-017, SEC-008, SEC-009, SEC-010, SEC-011, SEC-021, SEC-012, SEC-022, SEC-013, SEC-023, SEC-014, SEC-024, SEC-015, SEC-025, ARC-006, DAT-010, ASP-002, ASP-004, ASP-005, ASP-006, ASP-007, ASP-009, ASP-010, ASP-011, ASP-015, ASP-018, ASP-021, ASP-023, BLZ-009, BLZ-011, BLZ-012, BLZ-013, BLZ-014, BLZ-015, BLZ-016, BLZ-019, BLZ-021, CS-024, CS-030, CS-031, CS-032, MAU-012, MAU-013, OPS-013, OPS-017, SEC-018, SEC-019, SEC-020]
    gaps:
      - id: GAP-040
        gap: "SEC-005 (no package that isn't free for commercial use, in a commercial repo) has no check: nothing reads each package's license expression from its .nuspec and compares it with an allowlist (rules audit, 2026-11-12). Closed by ADR-0079: the shared .NET CI runs tools/Test-PackageLicenses.ps1, which reads every locked package's license from its .nuspec (an SPDX expression, or a license file or URL that a package entry must pin) against tools/package-licenses.json and the repo's .config/package-licenses.json, where a repo marks itself commercial; there, FluentAssertions 8 fails, naming AwesomeAssertions."
        status: closed
      - id: GAP-041
        gap: "Containers: the brief promised chiseled, non-root images and an image scan (Trivy), but no app builds an image yet. It belongs with the deployment pipeline (GAP-015) (rules audit, 2026-11-12)."
        status: proposed
        needs: "a Dockerfile for the sample on a chiseled base image, a Trivy scan in CI, and an ADR"
      - id: GAP-042
        gap: "SEC-012's first checks a tool can make don't exist yet: that logs hold no secrets or personal data (a test that captures a request's logs and finds neither the token nor the user's data), and that a deployed app reads its secrets from Key Vault with managed identity, which waits for the deployment pipeline (GAP-015) (rules audit, 2026-11-12). Microsoft's logging pages offer redaction (Microsoft.Extensions.Compliance.Redaction, with [LoggerMessage] parameters classified as sensitive) as the way to keep such data out; it would be a new dependency, chosen with the test (.NET best-practices pass, 2026-11-16)."
        status: proposed
        needs: "a log-capturing test in the sample, and a deployment that uses Key Vault"
      - id: GAP-005
        gap: "No code scanning: CodeQL is free on public repos but isn't set up. Closed by ADR-0036: codeql.reusable.yml runs in the kit's and every public app's CI (SEC-006, accepted 2026-11-09), and the kit's ruleset requires its results before merging."
        status: closed
        needs: "a GitHub Action (CodeQL) and a CI change"
      - id: GAP-006
        gap: "No rules for authentication, authorization or input validation defaults beyond the threat model in plans. Closed by ADR-0048: SEC-007 to SEC-010 (proposed) and the sample's API, which requires a signed-in user everywhere, validates tokens with JWT bearer, keeps each user's bookmarks apart and bounds every input."
        status: closed
  - id: reliability
    name: Reliability
    perfect: "Timeouts everywhere, retries only where they're safe, health checks, graceful shutdown and safe database migrations."
    sources:
      - "https://learn.microsoft.com/en-us/azure/well-architected/reliability/, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/dotnet/core/resilience/http-resilience, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/aspnet/core/host-and-deploy/health-checks, retrieved 2026-11-07"
    rules: [ARC-006, OPS-002, OPS-010, OPS-003, OPS-008, OPS-005, OPS-009, OPS-006, DAT-003, DAT-004, DAT-007, DAT-015, DAT-008, DAT-016, ASP-008, ASP-019, ASP-020, ASP-024, BLZ-005, BLZ-010, BLZ-018, BLZ-020, CS-001, CS-013, CS-022, CS-026, CS-027, CS-038, HST-001, HST-002, HST-004, MAU-007, MAU-008, MAU-011, MAU-014, NET-002, OPS-016, DAT-020, DAT-021, BLZ-017]
    gaps:
      - id: GAP-007
        gap: "No service defaults: apps don't get health checks or HTTP resilience (timeouts and retries) from the kit. Closed by ADR-0037: the sample's ServiceDefaults project and OPS-002, OPS-003 (accepted 2026-11-09)."
        status: closed
        needs: "packages"
      - id: GAP-008
        gap: "No rule for safe database migrations (backward-compatible steps, tested before deploy). Closed by ADR-0054: DAT-003 to DAT-005 (proposed) in docs/standards/data.md, and the shared app checks run Test-SafeMigrations.ps1 on every migration; ADR-0053 adds the database guide."
        status: closed
      - id: GAP-030
        gap: "Test-SafeMigrations.ps1 checks every EF Core migration in an app, but DAT-003 exempts a database on the user's device, such as a MAUI app's SQLite file: a MAUI app's ordinary migration that drops or renames a column is reported by the app checks (a warning while DAT-003 is a should, and skipped in an app whose profile answers has-server-database=no or names only maui; ADR-0089, ADR-0090), with advice (expand, then contract) that doesn't fit a single-version device database (ADR-0059)."
        status: proposed
        needs: "a change to the safe-migrations check"
  - id: observability
    name: Observability
    perfect: "Structured logs, metrics and traces through OpenTelemetry, with one ID following a request from end to end."
    sources:
      - "https://learn.microsoft.com/en-us/dotnet/core/diagnostics/observability-with-otel, retrieved 2026-11-07"
      - "https://aspire.dev/get-started/csharp-service-defaults/, retrieved 2026-11-07"
    rules: [ARC-006, OPS-001, ASP-003, HST-003]
    gaps:
      - id: GAP-043
        gap: "No service level objectives or alerts: an app sends telemetry (OPS-001) but nothing says what good service is (an availability and latency objective) or who is told when it's missed. They belong with the deployment pipeline and its hosting (GAP-015) (rules audit, 2026-11-12)."
        status: proposed
        needs: "an SLO per app in its plan or runbook, and alert rules in its hosting's infrastructure code"
      - id: GAP-009
        gap: "No OpenTelemetry defaults for logs, metrics and traces; plans name observability (ARC-006) but nothing sets it up. Closed by ADR-0037: the sample's ServiceDefaults project and OPS-001 (accepted 2026-11-09)."
        status: closed
        needs: "packages"
  - id: api-design
    name: API design
    perfect: "The right API style for the job (HTTP APIs, gRPC or SignalR), and for HTTP APIs: consistent resources, errors as Problem Details (RFC 9457), versioning, pagination and an OpenAPI contract."
    sources:
      - "https://learn.microsoft.com/en-us/azure/architecture/best-practices/api-design, retrieved 2026-11-07"
      - "https://www.rfc-editor.org/rfc/rfc9457, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/aspnet/core/grpc/comparison, retrieved 2026-11-07"
      - "owner, 2026-11-06"
    rules: [API-001, API-002, API-010, API-003, API-009, API-004, API-011, API-005, API-006, API-007, API-013, API-012]
    gaps:
      - id: GAP-010
        gap: "No guidance on choosing an API style: when HTTP APIs, gRPC, SignalR or GraphQL fit. Closed by ADR-0038: API-001 (proposed) and the plan-checklist skill."
        status: closed
      - id: GAP-011
        gap: "No HTTP API conventions (Problem Details, versioning, pagination) and no guidance on API packages (OpenAPI, Scalar, Asp.Versioning, client generation). Closed by ADR-0038: API-002 to API-004 (accepted 2026-11-09) and API-005, API-006 (proposed), the sample's API and docs/standards/api-design.md."
        status: closed
  - id: performance
    name: Performance
    perfect: "Hot paths benchmarked, database queries checked, caching only where measured, and load tests before a release."
    sources:
      - "https://learn.microsoft.com/en-us/azure/well-architected/performance-efficiency/, retrieved 2026-11-07"
      - "https://benchmarkdotnet.org/, retrieved 2026-11-07"
      - "https://learn.microsoft.com/aspnet/core/test/load-tests?view=aspnetcore-10.0, retrieved 2026-11-12"
    rules: [ARC-006, TST-009, DAT-009, OPS-007, OPS-011, ASP-017, BLZ-004, BLZ-008, BLZ-022, BLZ-023, CS-012, CS-023, CS-028, CS-029, CS-033, CS-039, DAT-022, DAT-023, MAU-002, MAU-004, MAU-006, MAU-009, MAU-010, MAU-016, OPS-015]
    gaps:
      - id: GAP-012
        gap: "No benchmarks or performance budgets for hot paths, and no load tests. ADR-0057 chose the load-testing tools (Locust by default, in GitHub Actions). Closed by ADR-0062: BenchmarkDotNet benchmarks and a Locust load test, each against a budget in the repo, run by the shared performance workflow off the required path (TST-009, proposed), proven on the sample. A load test of a deployed app waits for GAP-015."
        status: closed
  - id: supply-chain
    name: Supply chain and build
    perfect: "A pinned SDK and pinned packages, lock files, a vulnerability audit, reproducible builds, versions from release tags, and a software bill of materials (SBOM: a list of every component the app ships)."
    sources:
      - "https://learn.microsoft.com/en-us/nuget/concepts/security-best-practices, retrieved 2026-11-07"
      - "https://slsa.dev/, retrieved 2026-11-07"
      - "ADR-0020"
    rules: [SUP-001, SUP-002, SUP-003, SUP-013, SUP-004, SUP-014, SUP-005, SUP-006, SUP-007, SUP-015, SUP-008, SUP-009, SUP-010, SUP-011, SUP-012, SUP-018, SUP-016, SUP-017, CS-034, CS-035, CS-036]
    gaps:
      - id: GAP-013
        gap: "No SBOM is produced for an app's build. Closed by ADR-0055: the shared .NET CI writes a CycloneDX SBOM of each build's shipped projects, leaving out the projects MSBuild marks as tests, and uploads it as the 'sbom' artifact (SUP-009, proposed)."
        status: closed
      - id: GAP-014
        gap: "OpenSSF Scorecard, a tool that scores a repo's supply-chain security practices, isn't run; it would check this area from outside. Closed by ADR-0056: the kit and every new public app run it through scorecard.reusable.yml on main and weekly, publishing the score; an existing app runs it once it adds the template's scorecard.yml (SUP-010, proposed)."
        status: closed
      - id: GAP-023
        gap: "PMD, which the duplicate code check downloads in CI (ADR-0051), is pinned by version and SHA-256 in dotnet-ci.reusable.yml, where Dependabot can't see it: nothing tells the kit when PMD releases a new version or has a security advisory. The gitleaks image the secret scan runs had the same problem. Closed by ADR-0060: PMD's version sits in .config/pmd/pom.xml and the gitleaks image's tag and digest in .config/gitleaks/Dockerfile, both watched by Dependabot with the usual 7-day wait; on Dependabot's PMD PRs a workflow pins the new zip's SHA-256 from GitHub's digest, and CI checks every download against the committed pin, as before."
        status: closed
      - id: GAP-029
        gap: "PMD's zip is checked against a SHA-256 taken from GitHub's digest for the same release asset it downloads (ADR-0060), so a zip replaced 7 or more days before the pin is taken, or bad from its first upload, would be pinned as it is (Set-PmdPin refuses one changed more recently). Checking PMD's signature (the .asc beside each zip) against a pinned PMD release key would catch that too. Closed by ADR-0060's update of 2026-11-16: the pin job checks the zip's .asc with gpg against PMD's release key, committed in .config/pmd with its fingerprint (2EFA55D0785C31F956F2F87EA0B5CA1A4E086838, as PMD publishes it), before Set-PmdPin pins the zip's SHA-256; ADR-0060 says how to handle a key change."
        status: closed
      - id: GAP-033
        gap: "Playwright's installer downloads the browser its package version pins (Chromium, over HTTPS from Playwright's CDN) and checks no hash, so a download replaced there would run in an app's CI. ADR-0060 checks PMD against a committed SHA-256; this download has no such check. Microsoft's Playwright .NET container image, pinned by tag and digest where Dependabot moves it, would close it, once its .NET SDK can match global.json (ADR-0061, Option 3). Closed by ADR-0061's update of 2026-11-16: when a project uses Playwright, the shared CI's tests and the mutation run's Stryker run inside that image, pinned by tag and digest in the repo's own .config/playwright/Dockerfile, which Dependabot watches (with no cooldown for an MCR image: GAP-046) and whose version CI checks against Microsoft.Playwright's (tools/Invoke-WithPlaywrightImage.ps1). The container runs the SDK actions/setup-dotnet installed on the runner, since the image's own is the 10.0.1xx band."
        status: closed
      - id: GAP-046
        gap: "Dependabot moves Microsoft.Playwright (nuget) and the Playwright image pin (docker) in separate PRs, and CI fails each until both move, so a person brings the two into one PR by hand (ADR-0061's update of 2026-11-16). Dependabot's multi-ecosystem groups would open one PR for both, but GitHub's page doesn't say what happens to the NuGet entry's packages outside the group's patterns, so adopting it could change every NuGet update. Tested on a scratch repo on 2026-11-16 (ADR-0061's update): a NuGet package outside the group's patterns landed in the group's PR, and the PR's description named a Playwright bump its diff didn't make, so the kit keeps the by-hand step; whether the group joins the two moves wasn't shown. The same test's image PR said Dependabot couldn't apply its cooldown, for lack of a publication date from the registry; the kit's own first image PR got it too (PR 121, opened 2026-11-24, six days after its image was built), so the Playwright image's update waits no cooldown: its version waits for Microsoft.Playwright's, which it must match, but its digest is the one read on the image's first days, so it's re-read when moved onto the package PR (docs/standards/testing.md)."
        status: proposed
        needs: "Dependabot's multi-ecosystem groups to put a nuget and a docker update in one PR and leave the nuget entry's other packages out, retested on a scratch repo; then the kit's and the app template's dependabot.yml"
      - id: GAP-038
        gap: "Nothing notices nuget.org rotating its repository certificate before a restore fails: SUP-012's trust policy lists the certificates nuget.org's service index announced on 2026-11-13, and a package signed with a new one fails NU3004 in the kit and every app until someone runs dotnet nuget trust sync nuget.org (ADR-0066). A scheduled check that compares nuget.config with the service index, and opens a PR or issue when they differ, would catch it first. Closed by ADR-0066's update of 2026-11-16: nuget-trust.yml runs tools/Test-NuGetTrustedSigners.ps1 daily and opens an issue when nuget.config's certificates differ from the ones the service index announces."
        status: closed
      - id: GAP-050
        gap: "Nothing covers packaging a NuGet package well, which the kit's v0.2.0 move to a dotnet tool will need, and so will any app that ships a library: no rule or check asks for Source Link (debuggers fetch the exact source from the commit), a symbol package (.snupkg) pushed beside it, the package metadata nuget.org shows (license expression, project URL, readme, icon, tags), an author signature, a deterministic, reproducible build (the SDK builds deterministically by default and CI sets ContinuousIntegrationBuild in Directory.Build.props, but nothing checks a packed package), or a reserved nuget.org ID prefix, so nobody else can publish under the kit's names. Sources to read when it's planned: NuGet's package authoring best practices (https://learn.microsoft.com/nuget/create-packages/package-authoring-best-practices: Source Link, metadata, prefix reservation), .NET's library guidance on Source Link and NuGet (https://learn.microsoft.com/dotnet/standard/library-guidance/sourcelink, https://learn.microsoft.com/dotnet/standard/library-guidance/nuget: symbol packages, deterministic builds) and NuGet's package signing pages (author signing). It overlaps ADR-0085's gap note, which lists those library-guidance pages as audited but not re-read. Its trigger is the v0.2.0 dotnet tool; the owner approved recording it (2026-11-25)."
        status: proposed
        needs: "rules sourced from those pages, a pack check in CI, an author signing certificate (a paid option: its price is to be checked and listed when this is planned, ARC-012), and the owner's reservation of an ID prefix on nuget.org"
  - id: delivery
    name: Delivery
    perfect: "Every merge builds a release candidate; deploys go to staging, then production, with a tested rollback and no downtime; infrastructure is code."
    sources:
      - "https://dora.dev/, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/azure/well-architected/operational-excellence/, retrieved 2026-11-07"
      - "ADR-0023"
    rules: [SUP-006, DAT-004, DAT-006, DAT-011, DAT-013, DAT-014, DAT-017, DAT-018, DAT-019]
    gaps:
      - id: GAP-015
        gap: "No deployment pipeline: ADR-0023 decided on manual promotion to production, but nothing deploys an app yet. When it does, it applies migrations with a bundle before the new version takes traffic (DAT-004), and should run the previous release's tests against the new schema (ADR-0054, Option 4)."
        status: proposed
        needs: "cloud resources and cost"
      - id: GAP-016
        gap: "No infrastructure as code for an app's cloud resources."
        status: proposed
        needs: "cloud resources and cost"
      - id: GAP-024
        gap: "No check that an app's cloud database keeps its free-tier guard on (DAT-006): the guard is a setting in infrastructure code, which apps don't have yet (GAP-016)."
        status: proposed
        needs: "infrastructure as code first (GAP-016)"
  - id: docs
    name: Docs and decisions
    perfect: "A README a stranger can follow, an ADR for every significant choice, runbooks for operating the app, and API docs; each kind written for its purpose (tutorial, how-to, reference or explanation)."
    sources:
      - "https://diataxis.fr/, retrieved 2026-11-07"
      - "ADR-0016"
    rules: [ARC-005, ARC-015, ARC-006, DOD-001, OPS-004, OPS-012]
    gaps:
      - id: GAP-017
        gap: "No runbooks: nothing says how to operate, recover or roll back an app. Closed by ADR-0047: every app gets docs/runbook.md from a template, a how-to guide for each operating task, and the shared app checks run Test-Runbook.ps1 on it (OPS-004, proposed)."
        status: closed
  - id: ui
    name: UI and accessibility
    perfect: "Every UI meets WCAG 2.2 AA; UI logic lives in testable code (MVVM for MAUI), not in pages."
    sources:
      - "https://www.w3.org/TR/WCAG22/, retrieved 2026-11-07"
      - "https://learn.microsoft.com/en-us/dotnet/architecture/maui/mvvm, retrieved 2026-11-07"
      - "ADR-0008"
    rules: [ARC-003, ARC-004, ARC-006, UI-001, UI-002, UI-003, UI-004, MAU-005, BLZ-025]
    gaps:
      - id: GAP-018
        gap: "No rule requires WCAG 2.2 AA or checks it: only the plan checklist asks about accessibility (ARC-006, the plan-checklist skill). GAP-004 adds the tests. Closed by ADR-0046: UI-001 (proposed) in docs/standards/ui.md, which the plan-checklist skill points at; its automated check waits for GAP-004."
        status: closed
      - id: GAP-032
        gap: "No automated UI tests for MAUI or desktop apps: UI-001 and its accessibility checks stay manual there, with each platform's tools, and nothing drives a native UI the way Playwright drives a browser (Appium for MAUI, or a Windows UI Automation driver for desktop). See also GAP-031: the intake offers a MAUI app browser test tools (ADR-0061)."
        status: proposed
        needs: "a native UI test tool (an ADR and packages), and CI runners with emulators or devices"
      - id: GAP-036
        gap: "The kit's web UI fixture uses static server rendering with enhanced navigation only, so nothing shows how to test a page with an interactive render mode (Server, WebAssembly or Auto), where a click made before the component is interactive is lost, nor proves it in CI (ADR-0061). Closed by ADR-0061's update of 2026-11-16: the fixture's /interactive page (Interactive Server) keeps its button disabled until RendererInfo.IsInteractive, as Microsoft's render modes page shows; its Playwright test waits for the button to be enabled before it clicks, another checks the prerendered page sends it disabled, and axe checks the page; docs/standards/testing.md documents the pattern for every interactive render mode."
        status: closed
  - id: process
    name: Process
    perfect: "Short-lived branches merged by pull request with a merge commit, readable commit history, an independent review before the owner's, and an agent that reports with evidence and asks before risky steps."
    sources:
      - "ADR-0007"
      - "ADR-0010"
      - "ADR-0026"
      - "owner, 2026-10-26"
    rules: [GIT-001, GIT-002, GIT-003, GIT-004, GIT-005, COM-001, COM-002, COM-003, COM-004, COM-005, COM-006, COM-007, DOD-002, DOD-003, DOD-004, DOD-005, DOD-006]
    gaps:
      - id: GAP-044
        gap: "The asks in .claude/settings.json match a command's text, so a quoted or escaped spelling, joined short options such as git push -qf, or a command inside ( ), @( ) or $( ) gets past them (ADR-0075, Known limits). Closed by ADR-0077: a PreToolUse hook, tools/Invoke-CommandGuard.ps1, resolves each Bash or PowerShell command with PowerShell's own parser or a POSIX tokenizer before it runs. It asks when an ask rule covers the resolved command (its short options split, past Claude Code's wrappers, its paths in plain form), when code runs inside a PowerShell argument, and when a command an ask rule names takes a value built as it runs. Claude Code's sandbox doesn't run on native Windows."
        status: closed
      - id: GAP-051
        gap: "The command guard (ADR-0077) doesn't resolve a command run from a string (bash -c, pwsh -Command, Invoke-Expression, eval), which prompts today only because no allow rule covers it; doesn't see Bash name an array element as a plain word, whose index is arithmetic (printf -v 'a[i]', unset 'a[i]', [[ -v a[i] ]], a=([i]=1)), nor a [[ ]] comparison after && or || ([[ -n y && i -eq 0 ]]), nor a variable filled through variable: by another spelling (> variable:\\b, Set-Content variable:b); doesn't see what a file holds when a program reads it for itself (gh pr create --body-file ./.env, or git add -f and a push), which can send a secret; doesn't ask for a built value in a command no ask rule names, such as a parent segment from an expansion (cat ./${P:-..}/x); and reads only the project's ask rules, not the user's or managed ones, from the main checkout in a desktop-app worktree session (ADR-0077, Known limits). Closed on the owner's narrowing (2026-11-28: no new prompts for routine work): the guard now asks when a file argument matches a Read deny rule, and a corpus test shows no routine kit command asks; the other forms are accepted in ADR-0077's Known limits, since the guard is a net against accidents, not a sandbox."
        status: closed
---

# Quality scorecard

The kit's goal is that an app built with it ends up as close to a "perfect" .NET app as possible (owner, 2026-11-06). This page says what "perfect" means, area by area, and how far the kit's rules get an app there (ADR-0034).

Each area in the front matter above has:

- **perfect:** what a perfect app looks like in that area, from the sources listed with it;
- **rules:** the kit rules in `docs/standards/` that cover it;
- **gaps:** what's missing, each with an id, a status (`proposed`, `planned` or `closed`) and, where it applies, what it needs from the owner (a package, a CI change, cost).

## The score

`tools/Test-Scorecard.ps1 -Update` writes this table from the rules. A rule counts as **advisory** when every part of its `enforcement` is advisory: only the agents' instructions and code review stand behind it. A rule with any gate part counts as **checked by a tool**, even when another part is advisory or the gate runs only in the kit, so that number is an upper bound (ADR-0063). Every rule in force is counted by its strength, must, should or consider (ADR-0090). A rule can serve more than one area, so the rows add up to more than the overall line, which counts each rule once.

<!-- scorecard-table:start -->
| Area | Rules in force | Must | Should | Consider | Checked by a tool | Advisory | Open gaps |
|---|---|---|---|---|---|---|---|
| Architecture | 31 | 15 | 16 | 0 | 10 | 21 | 4 |
| Craft | 21 | 15 | 6 | 0 | 12 | 9 | 0 |
| Proportion | 3 | 3 | 0 | 0 | 1 | 2 | 0 |
| Code | 43 | 18 | 25 | 0 | 12 | 31 | 0 |
| Tests | 15 | 9 | 6 | 0 | 6 | 9 | 2 |
| Security | 55 | 43 | 12 | 0 | 14 | 41 | 2 |
| Reliability | 40 | 25 | 14 | 1 | 8 | 32 | 1 |
| Observability | 4 | 4 | 0 | 0 | 2 | 2 | 1 |
| API design | 12 | 6 | 6 | 0 | 5 | 7 | 0 |
| Performance | 25 | 11 | 14 | 0 | 3 | 22 | 0 |
| Supply chain and build | 21 | 14 | 7 | 0 | 12 | 9 | 2 |
| Delivery | 9 | 6 | 3 | 0 | 1 | 8 | 3 |
| Docs and decisions | 6 | 5 | 1 | 0 | 3 | 3 | 0 |
| UI and accessibility | 9 | 4 | 5 | 0 | 3 | 6 | 1 |
| Process | 17 | 17 | 0 | 0 | 6 | 11 | 0 |

**Overall:** 293 rules in force (180 must, 112 should, 1 consider), 89 checked by a tool and 204 advisory; 16 open gaps.

| Ruleset | Rules in force | Must | Should | Consider |
|---|---|---|---|---|
| Core (every app type) | 168 | 110 | 57 | 1 |
| ASP.NET Core Web API | 241 | 155 | 85 | 1 |
| Blazor Web App | 260 | 162 | 97 | 1 |
| .NET MAUI | 192 | 119 | 72 | 1 |

Open gaps:

- **GAP-026** (Architecture, proposed; needs a CI change): Nightly mutation testing (mutation.reusable.yml) and the Dependabot lock-file refresh (dependabot-lockfiles.reusable.yml, which apps call too) run on Linux against the whole solution, so they can't build one with MAUI or desktop projects; they need the solution filter the .NET CI uses, or a Windows runner for the lock files (ADR-0059).
- **GAP-028** (Architecture, proposed; needs a MAUI workload on the owner's machine to make the fixture's lock files, and a CI change): No MAUI sample or fixture runs the shared CI's Windows and macOS jobs, so they're proven only when the first MAUI app does: the iOS compile on Windows without a Mac, the macOS runner's default Xcode, the runners' Android SDK, and the checks that move to Windows (code shape, duplicate code with PMD's batch launcher, the SBOM) are untested (ADR-0059).
- **GAP-031** (Architecture, proposed): The new-app intake (ADR-0058) treats a MAUI app like a web app: its hosting card offers only web hosts, with no app-store distribution or its prices, and its UI and functional test kinds default to browser and WebApplicationFactory tools, which don't test a MAUI app (ADR-0059).
- **GAP-048** (Architecture, proposed; needs per type: rules sourced from its docs/inventory pages, a ruleset ADR and an app-types.yml entry): No rulesets yet for the app types ADR-0084 lists as not supported: WPF, Windows Forms, WinUI 3, Blazor Hybrid, Razor Pages and MVC, and workers and console apps. Their Microsoft Learn pages are inventoried in docs/inventory/, marked as not a supported type yet, and the rules first written for them were removed from docs/standards. Each type needs its rules sourced from its inventory pages (the source-a-rule skill), its own ruleset ADR and an entry in docs/standards/app-types.yml. The owner, 2026-11-18: "We want to be sure to author the rules for the 'unsupported' app types in the future. Please don't let us forget that!"
- **GAP-052** (Tests, proposed; needs a FunctionalTests project for fixtures/WebUi's host, unblocked by PR 153; then a change to tools/Test-TestMatrix.ps1 that requires one for a web UI host): TST-003's test matrix check (ADR-0099) doesn't require a FunctionalTests project for a web UI host, though the brief's matrix asks for one per host and the shared host checks run on a web UI host too (ADR-0081's update of 2026-11-25): the kit's blazor reference app, fixtures/WebUi, which the blazor fresh-app job uses as its probe, has none, so a blazor-only app's host checks (OPS-001, OPS-002, OPS-003, OPS-005, SEC-011, API-002, CRF-013) don't run. The shared host checks skip the token checks for a host that signs nobody in since PR 153 (AppHost's SignsUsersIn), which is what a fixture FunctionalTests project needed.
- **GAP-049** (Tests, proposed; needs the maui leg: a MAUI probe and its fresh-app jobs on Windows and macOS, after GAP-028): No check proves the kit's output: CI should generate a fresh app of each supported type from the kit (Export-KitApp, no GitHub repo), build it, and run every gate, its secret scan included (a quote the kit skips only by a `.gitleaksignore` fingerprint would still fail an app's scan, ADR-0024), so a kit change that would produce an app failing its own rules fails the kit's CI first. Narrowed by ADR-0095: the kit's CI exports a fresh web-api app and a fresh blazor app with tools/New-FreshApp.ps1, each with the kit's own reference app of its type as its probe (the sample, and the web UI fixture), and runs an app's three required checks on each through the shared workflows' app-bundle input; the jobs aren't required, but a red one blocks a merge. Open for the maui leg: it needs the Windows and macOS jobs proven first (GAP-028), and the owner put MAUI after the practice run.
- **GAP-041** (Security, proposed; needs a Dockerfile for the sample on a chiseled base image, a Trivy scan in CI, and an ADR): Containers: the brief promised chiseled, non-root images and an image scan (Trivy), but no app builds an image yet. It belongs with the deployment pipeline (GAP-015) (rules audit, 2026-11-12).
- **GAP-042** (Security, proposed; needs a log-capturing test in the sample, and a deployment that uses Key Vault): SEC-012's first checks a tool can make don't exist yet: that logs hold no secrets or personal data (a test that captures a request's logs and finds neither the token nor the user's data), and that a deployed app reads its secrets from Key Vault with managed identity, which waits for the deployment pipeline (GAP-015) (rules audit, 2026-11-12). Microsoft's logging pages offer redaction (Microsoft.Extensions.Compliance.Redaction, with [LoggerMessage] parameters classified as sensitive) as the way to keep such data out; it would be a new dependency, chosen with the test (.NET best-practices pass, 2026-11-16).
- **GAP-030** (Reliability, proposed; needs a change to the safe-migrations check): Test-SafeMigrations.ps1 checks every EF Core migration in an app, but DAT-003 exempts a database on the user's device, such as a MAUI app's SQLite file: a MAUI app's ordinary migration that drops or renames a column is reported by the app checks (a warning while DAT-003 is a should, and skipped in an app whose profile answers has-server-database=no or names only maui; ADR-0089, ADR-0090), with advice (expand, then contract) that doesn't fit a single-version device database (ADR-0059).
- **GAP-043** (Observability, proposed; needs an SLO per app in its plan or runbook, and alert rules in its hosting's infrastructure code): No service level objectives or alerts: an app sends telemetry (OPS-001) but nothing says what good service is (an availability and latency objective) or who is told when it's missed. They belong with the deployment pipeline and its hosting (GAP-015) (rules audit, 2026-11-12).
- **GAP-046** (Supply chain and build, proposed; needs Dependabot's multi-ecosystem groups to put a nuget and a docker update in one PR and leave the nuget entry's other packages out, retested on a scratch repo; then the kit's and the app template's dependabot.yml): Dependabot moves Microsoft.Playwright (nuget) and the Playwright image pin (docker) in separate PRs, and CI fails each until both move, so a person brings the two into one PR by hand (ADR-0061's update of 2026-11-16). Dependabot's multi-ecosystem groups would open one PR for both, but GitHub's page doesn't say what happens to the NuGet entry's packages outside the group's patterns, so adopting it could change every NuGet update. Tested on a scratch repo on 2026-11-16 (ADR-0061's update): a NuGet package outside the group's patterns landed in the group's PR, and the PR's description named a Playwright bump its diff didn't make, so the kit keeps the by-hand step; whether the group joins the two moves wasn't shown. The same test's image PR said Dependabot couldn't apply its cooldown, for lack of a publication date from the registry; the kit's own first image PR got it too (PR 121, opened 2026-11-24, six days after its image was built), so the Playwright image's update waits no cooldown: its version waits for Microsoft.Playwright's, which it must match, but its digest is the one read on the image's first days, so it's re-read when moved onto the package PR (docs/standards/testing.md).
- **GAP-050** (Supply chain and build, proposed; needs rules sourced from those pages, a pack check in CI, an author signing certificate (a paid option: its price is to be checked and listed when this is planned, ARC-012), and the owner's reservation of an ID prefix on nuget.org): Nothing covers packaging a NuGet package well, which the kit's v0.2.0 move to a dotnet tool will need, and so will any app that ships a library: no rule or check asks for Source Link (debuggers fetch the exact source from the commit), a symbol package (.snupkg) pushed beside it, the package metadata nuget.org shows (license expression, project URL, readme, icon, tags), an author signature, a deterministic, reproducible build (the SDK builds deterministically by default and CI sets ContinuousIntegrationBuild in Directory.Build.props, but nothing checks a packed package), or a reserved nuget.org ID prefix, so nobody else can publish under the kit's names. Sources to read when it's planned: NuGet's package authoring best practices (https://learn.microsoft.com/nuget/create-packages/package-authoring-best-practices: Source Link, metadata, prefix reservation), .NET's library guidance on Source Link and NuGet (https://learn.microsoft.com/dotnet/standard/library-guidance/sourcelink, https://learn.microsoft.com/dotnet/standard/library-guidance/nuget: symbol packages, deterministic builds) and NuGet's package signing pages (author signing). It overlaps ADR-0085's gap note, which lists those library-guidance pages as audited but not re-read. Its trigger is the v0.2.0 dotnet tool; the owner approved recording it (2026-11-25).
- **GAP-015** (Delivery, proposed; needs cloud resources and cost): No deployment pipeline: ADR-0023 decided on manual promotion to production, but nothing deploys an app yet. When it does, it applies migrations with a bundle before the new version takes traffic (DAT-004), and should run the previous release's tests against the new schema (ADR-0054, Option 4).
- **GAP-016** (Delivery, proposed; needs cloud resources and cost): No infrastructure as code for an app's cloud resources.
- **GAP-024** (Delivery, proposed; needs infrastructure as code first (GAP-016)): No check that an app's cloud database keeps its free-tier guard on (DAT-006): the guard is a setting in infrastructure code, which apps don't have yet (GAP-016).
- **GAP-032** (UI and accessibility, proposed; needs a native UI test tool (an ADR and packages), and CI runners with emulators or devices): No automated UI tests for MAUI or desktop apps: UI-001 and its accessibility checks stay manual there, with each platform's tools, and nothing drives a native UI the way Playwright drives a browser (Appium for MAUI, or a Windows UI Automation driver for desktop). See also GAP-031: the intake offers a MAUI app browser test tools (ADR-0061).
<!-- scorecard-table:end -->

## Keeping it current

- Every rule in force must be named by at least one area here, or the check fails in CI.
- Closing a gap is its own pull request: it adds or changes rules and marks the gap `closed`. Gaps that need cost or cloud resources wait for the owner's OK in both modes; in review mode, so do gaps that need a package or a CI change (ADR-0035).
- After changing a rule or an area, run `./tools/Test-Scorecard.ps1 -Update` and commit the table.

Checks catch mechanical mistakes, not design. A well-tested, warning-free app can still be over-engineered or awkward to use; that judgment stays with code review and the owner.
