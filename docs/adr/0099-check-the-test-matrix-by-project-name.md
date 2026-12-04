# ADR-0099: Check TST-003's test matrix by project name

- **Status:** Proposed
- **Date:** 2026-11-28

## Context

TST-003 (owner, accepted) gives each part of an app the test kinds in the brief's test matrix (§6.7): one unit test project per production project (`X.Tests`), plus the shared `IntegrationTests`, `FunctionalTests` (one per host), `E2E.Tests` and `Architecture.Tests` projects. The matrix by part:

- **Domain:** unit tests, required.
- **Application:** unit tests, and functional tests through the API.
- **Infrastructure:** integration tests.
- **API endpoints:** functional tests.
- **Blazor components and MAUI view models:** unit tests (bUnit, view-model tests), and UI tests of the key flows.
- **Every part:** architecture tests.

Nothing in an app noticed a missing test project until review (scorecard GAP-027). ADR-0058 put the check off (its option 5) until ARC-009 (ADR-0052), which settles which projects an app has, was accepted. The owner accepted it on 2026-11-25, with ADR-0090's pull request. On 2026-11-25 he also listed GAP-027 among the gaps that land before v0.1.0.

What's already decided limits the answer:

- **Parts are named by their last segment.** ARC-001's module projects are named this way (`.Domain`, `.Application`, `.Infrastructure`, `.Contracts`, a presentation project), and ARC-009 says a console tool, a worker or a library is one project and its tests.
- **The shared architecture tests read parts by name** (`tools/AppTests/Architecture/DeclarationTests.cs`, `s_layerEndings`: `.Domain`, `.Contracts`, `.Application`, `.Infrastructure`, `.Api`, `.Web`, `.Presentation`, compared case-sensitively). The shared host checks are compiled into every `*.FunctionalTests` project (ADR-0081).
- **Test-side projects are read by name too.** The coverage gate treats a project whose name ends in `Tests`, or a benchmarks project (`*.Benchmarks`, ADR-0062), as test-side. It also fails a production project that no test loads (TST-004). A UI project (UseMaui, UseWPF, UseWindowsForms or UseWinUI) can't be loaded by any test project and is exempt (ARC-010, `Get-UiProject.ps1`).
- **A component needs bUnit tests only when it has logic of its own** (`docs/standards/testing.md`). A tool can't tell whether it has.
- **The kit's reference apps have to pass.** CI's fresh-app jobs (ADR-0095) export a web-api app and a blazor app, and the kit's own solution runs the shared CI. The sample (the web-api probe) has Domain.Tests, Application.Tests, IntegrationTests, FunctionalTests and Architecture.Tests. The web UI fixture (the blazor probe) has only E2E.Tests.

## Options

### Option 1: Read each project's part from its name, and a web UI from its own Razor files

`tools/Test-TestMatrix.ps1` reads the solution, decides each production project's part, and checks the solution for the test projects that part needs.

The part comes from the name's last segment, compared case-sensitively as the architecture tests compare it. A web UI is a project with its own `.razor` or `.cshtml` files, outside `bin/`, `obj/` and any nested project. Each part needs:

| Part | Needs |
|---|---|
| `.Domain` | its own `<name>.Tests` |
| `.Application` | its own `<name>.Tests` and a `*.FunctionalTests` |
| `.Infrastructure` | a `*.IntegrationTests` |
| `.Api`, `.Presentation` | a `*.FunctionalTests` |
| `.Contracts` | a `*.FunctionalTests` (the snapshot and ContractTypeTests run there) |
| `.ServiceDefaults` | a `*.FunctionalTests` (the host wiring the host checks test) |
| `.AppHost` (Aspire) | nothing of its own: it only starts the hosts, and Aspire testing drives it from a functional or E2E project |
| a web UI | a `*.E2E.Tests` |
| none of these, and not a layer (a tool, a worker, a library) | its own `<name>.Tests` |
| a solution with any layer | a `*.Architecture.Tests` |

The table follows the matrix part by part, not TST-003's shorthand "one test project per production project". The matrix gives Infrastructure integration tests, endpoints functional tests and a web UI browser tests, with no unit project of their own. The sample shows that reading: no Infrastructure, Contracts, Api or ServiceDefaults test project of their own, and TST-003's own enforcement says the shared IntegrationTests and FunctionalTests cover them.

Rows combine: a `.Presentation` with Razor components needs both its FunctionalTests and its E2E.Tests. Test-project names match case-insensitively, as file systems and MSBuild compare them.

Some projects aren't judged: test-side, UI and non-C# projects. A project the solution lists but that isn't there fails, as a broken solution.

Findings are TST-003's, written through the rule-strength module (ADR-0089, ADR-0090; the rule-status module until PR 152 merged main into its strengths), with the project file as the annotation's place. The layer list is the architecture tests' own, and a Pester test checks the two agree (CRF-003). Which projects are test-side or UI, and which files are a project's own, move to `KitSolution.psm1`. The coverage gate, `Get-UiProject.ps1` and `Test-EmptyProjects.ps1` read them from there too.

- **Trade-offs:** It needs no new file, package or convention: it reads the names ARC-001, ARC-009 and the architecture tests already use, and the kit's solution and both fresh apps pass unchanged. It checks kinds of test, not coverage. It doesn't tell which module a shared IntegrationTests or FunctionalTests project covers, but the coverage gate fails a production project no test loads. A project named against the convention is judged as a project of no part, so it needs its own `.Tests`. That shows the misnaming rather than hiding it.
- **Reversibility:** Easy: drop the CI step and the script.
- **Risk:** Low. It can't see three things, which stay advisory:
  - bUnit tests for a component with logic;
  - a web UI host's FunctionalTests, which the fixture doesn't have (GAP-052);
  - whether a test project holds tests of its kind.

### Option 2: Require each test project to reference the production project it covers

The same parts, but a `*.IntegrationTests` must reference each Infrastructure project, and a `*.FunctionalTests` each API, through its `ProjectReference` items.

- **Trade-offs:** It's more precise for an app with several modules. But the matrix's own "Application, functional through the API" goes through a transitive reference. Reading transitive references means MSBuild evaluation or a reference-graph walk, for what the coverage gate already catches: a project no test loads.
- **Reversibility:** Easy.
- **Risk:** Medium. A reference written through `$(...)` or in Directory.Build.props isn't seen without evaluation, so a correct app could fail.

### Option 3: Each app declares its projects' parts in a file the check reads

For example, a `parts` list in `docs/app-profile.md` or a `.config` file.

- **Trade-offs:** It's explicit, and it fits any naming. But it states a second time what the names already say, against CRF-003, and every new project needs an edit to a file the build doesn't read, which goes stale.
- **Reversibility:** Moderate. Apps would hold the file.
- **Risk:** Medium. A stale list passes a project without tests.

## Recommendation

Option 1: it reads the structure ARC-001 and ARC-009 already settle, by the same names the shared architecture tests use, and passes the kit's reference apps unchanged. Its blind spots are covered by the coverage gate or recorded as GAP-052.

## Decision

Proposed (auto mode, ADR-0035). It closes GAP-027, which the owner listed for v0.1.0 on 2026-11-25. The owner accepts or changes it.

## Consequences

- **New script:** `tools/Test-TestMatrix.ps1`, with `tools/tests/Test-TestMatrix.Tests.ps1`. `dotnet-ci.reusable.yml` runs it after the empty-projects check, for the kit and every app, and `Export-KitApp` copies it to an app's `.kit/tools/`.
- **TST-003:** its enforcement gains a kit-and-app gate. Each rule whose shared architecture tests or host checks said "an app without that project isn't checked until GAP-027" now says the check notices it. The host-check rules say a web UI host doesn't need a FunctionalTests project yet (GAP-052).
- **The fail-or-warn rule:** TST-003's strength decides, from `rule-strength.json`. It's must for now, with its origin not yet traced (ADR-0090 decision 9), so a finding fails the check. At should, a finding would be a warning on the project's file, and where an app's profile rules TST-003 out, the findings are summed up as not judged (ADR-0089, ADR-0090). A test passes its own strengths file through `-RuleStrengthPath`.
- **Existing apps:** an app fails it at its next kit sync if it lacks a test project its parts need, and adding the project fixes it. No app outside the kit existed when this was written; the practice run's first app starts with it.
- **New gap, GAP-052:** a web UI host's FunctionalTests, which the brief's "FunctionalTests per host" asks for. The web UI fixture has none, so the blazor fresh app would fail. Closing it means giving the fixture a FunctionalTests project for its host, which PR 153 made possible: the shared host checks now skip the token checks for a host that signs nobody in. Then the check can require one for a web UI host.
- **MAUI, later:** UI projects aren't judged, and a view-model library counts as a project of no part, which needs its own `.Tests`, as the brief's view-model tests ask. A MAUI library named `.Presentation` would be asked for a FunctionalTests project. That's to settle when maui gets a fresh-app probe (GAP-049).

## Pillars affected

- **Reliability:** each part's tests exist before code review, so a part can't ship without its kind of test.
- **Operational Excellence:**
  - one finding for each missing test project, naming the project and what to add;
  - the project file is the annotation's place;
  - a summary line.
- **Security:** none directly. The host checks that gate security rules (SEC-008, SEC-011, SEC-013, SEC-017) now run in every app with an API, because its FunctionalTests project has to exist.
- **Cost Optimization:** free; under a second of CI.
- **Performance Efficiency:** not affected.

## Sources

- owner, 2026-11-25 (ARC-009 accepted; GAP-027 before v0.1.0)
- ADR-0052, ADR-0058, ADR-0081, ADR-0089, ADR-0095
- the kit's brief, §6.7 (test matrix)
