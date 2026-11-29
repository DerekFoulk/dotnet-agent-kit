# ADR-0081: The kit's shared tests compile into an app's own test projects

- **Status:** Accepted
- **Date:** 2026-11-16

## Context

GAP-037 lists 24 rules whose only gate is a test in the kit's sample app or web UI fixture. An app gets the rules but not the tests, so for an app each rule says "advisory, until the app follows the sample" (ADR-0063). The owner chose on 2026-11-16 to finish the free gaps before v0.1.0, and this is one.

The 24 rules fall into four groups:

- **The same in every app, from its compiled code** (6): ARC-001, ARC-003, CRF-006, CRF-007, CRF-014 and the endpoint part of SEC-013. They check which layers an assembly references and which namespaces depend on each other. The sample's Architecture.Tests check them with ArchUnitNET (ADR-0003).
- **The same in every app, from its running host** (10): parts of API-002 and API-003, CRF-013, OPS-001, OPS-002, OPS-003, OPS-005, SEC-007 (SEC-017's since 2026-11-27), SEC-008 and SEC-011. These are health endpoints, Problem Details for an unknown route, the OpenAPI document hidden in Production, container validation, shutdown timeout, telemetry, the resilience handler, sign-in required by default, and host filtering and HSTS. Checking them means starting the app, which needs its own test database and sign-in. The sample's FunctionalTests start it through their `ApiHost`.
- **Each app's own behavior** (6): API-004 (paging), API-006 and SEC-010 (validation of each field), API-007 (201 with a Location), SEC-009 (each user sees only their data) and OPS-006 (each settings section validated). A test needs the app's own endpoints and data.
- **Others' gaps** (2): TST-003, whose missing-project check is GAP-027, and UI-001, which an app's own axe tests gate once it writes them (UI-002).

The decision has some constraints:

- An app starts with no projects (ADR-0032).
- A kit file in an app is replaced by the sync at each kit release (ADR-0044).
- Publishing a package is a public release, which is the owner's call (ADR-0078 weighed the same thing for the code shape tool).
- ARC-009's empty-projects check fails a project with no source of its own (ADR-0052).

## Options

### Option 1: Shared test source, compiled into the app's own test projects

The kit writes each shared test once, in `tools/AppTests`. The export puts it in an app's `.kit/tools/AppTests`, as ADR-0078 does for the code shape tool. `tests/Directory.Build.props` is the kit's test settings, which every app gets and the sync keeps current. It compiles the shared tests into the app's TST-003 projects by name: the architecture tests into `*.Architecture.Tests`, and later the host checks into `*.FunctionalTests`.

The test project supplies what only the app knows, in its own part of a partial class:

- for the architecture tests, its assemblies by layer (`AppLayers`);
- for the host checks, how to start it with its test database and sign-in.

That part is the project's own code, so ARC-009's check passes. The project doesn't build until the part exists, so an app can't drop it by accident.

- **Trade-offs:** One source for each test (CRF-003): the sample's own copies go, and it runs the shared tests through its own part, so the kit's CI proves them. They run in `dotnet test` like the app's other tests: in the shared CI with no workflow change, locally, and under the coverage and mutation runs. A fix reaches every app with the next sync. An app needs the TST-003 project for the gate to apply. Until GAP-027's check, an app without one isn't checked. **Update (2026-11-28):** that check is built (ADR-0099): an app with a layered project and no Architecture.Tests project, or an API, application, contracts or service defaults project and no FunctionalTests project, fails it; a web UI host needs none yet (GAP-052).
- **Reversibility:** Easy. Dropping the include from `tests/Directory.Build.props` leaves each app's part as an unused partial, to delete.
- **Risk:** Low to medium. The shared source must build under every app's analyzers, which are the kit's (STY-003), and a newer SDK's new warning would fail them all at once; the sample's build catches it first. A layer project left out of `AppLayers` would go unchecked, so a test fails when a project the tests reference has a layer's name ending but isn't declared.

### Option 2: Test projects in the app template

`templates/app` gets an Architecture.Tests and a FunctionalTests project, copied once into each new app, which then owns and edits them.

- **Trade-offs:** Familiar: an app's tests look like the sample's. But an app has no production code at first, so the projects would have nothing to reference or compile against. Once the app edits them, a kit fix can't reach them: the copies drift, the problem the sync exists to solve (ADR-0032). The sample keeps its own copy as a third source.
- **Reversibility:** Medium: each app's copies are its own.
- **Risk:** Medium: drift, and template projects that don't build.

### Option 3: A kit check the shared CI runs over the built app

A kit tool, like Kit.CodeShape, reads the app's built assemblies after the build and checks layer references and namespace cycles.

- **Trade-offs:** No app code at all, and it can't be skipped by leaving out a project. But it covers only the first group. It can't start the app to check the second, since it doesn't know the app's database or sign-in. It's a second test runner beside `dotnet test`, and the layers would have to be guessed from project names. Package names can end the same way (`Microsoft.AspNetCore.Components.Web`).
- **Reversibility:** Easy.
- **Risk:** Medium: guessed layers, and half the rules left out.

### Option 4: Publish the shared tests as a NuGet test library

- **Trade-offs:** The usual way to share test code. But it means publishing a package, which is the owner's call, and a release pipeline before the kit's move to a .NET tool (ADR-0078, Option 2).
- **Reversibility:** Medium.
- **Risk:** Medium.

## Recommendation

Option 1: it keeps one source per test, runs where the app's tests already run, and reaches the host checks, which Option 3 can't.

## Decision

Accepted (auto mode, 2026-11-16): the owner asked for the free gaps to be finished, and Option 1 needs no publish, package or money.

## Consequences

**The architecture tests:**

- `tools/AppTests/Architecture` holds them: `LayerTests`, `SharedLibraryTests`, `EndpointTests`, `NamespaceCycleTests` with its fixtures, and `DeclarationTests`.
- `sample/Directory.Build.props`, which an app gets as `tests/Directory.Build.props`, compiles them into every `*.Architecture.Tests` project and adds ArchUnitNET. It reads them from `.kit/tools/AppTests` when that folder exists, otherwise from `tools/AppTests`.
- The sample's Architecture.Tests keeps only its `AppLayers.cs`. Its LayerTests, SharedLibraryTests and NamespaceCycleTests moved into the shared source. SharedLibraryTests and NamespaceCycleTests check what they did. The rest changed:
  - **Layer dependencies** are read from each assembly's references, not from ArchUnitNET's type dependencies. The compiler records a reference only to an assembly whose code it uses, so this is as strict between assemblies.
  - **Each theory runs once per declared assembly**, so a module added later is checked without a new test.
  - **The endpoint check** looks at classes named `...Endpoints` or `...Controller`. In an API (an assembly named `.Api`) it fails when it finds none, as the sample's did, so endpoints moved under another name don't pass unchecked. In another front end, such as a web UI, it checks whatever it finds, which may be nothing. Endpoints mapped in another class, or in `Program.cs`, aren't seen. Code review checks those, and so does the OpenAPI part of SEC-013 (the ContractTests).

**Rules:**

- ARC-001, ARC-003, CRF-006, CRF-007, CRF-014 and SEC-013's endpoint part now gate in apps too (`in: [kit, app]`), once the app has an Architecture.Tests project.
- SEC-013's OpenAPI part stays advisory for apps until the host checks.

**Tests and docs:**

- `tools/tests/Export-KitApp.Tests.ps1` builds an exported app with a domain and an infrastructure project. Its Architecture.Tests passes. Once the domain uses the infrastructure, it fails, naming both.
- `docs/standards/testing.md` ("Shared tests") and the app's AGENTS.md describe it.

**Next:** the host checks follow in their own PR, with the same pattern for `*.FunctionalTests`. GAP-037 stays open until then.

**An app that already copied the sample's architecture tests** has to do three things at its next sync. Its build fails until it does the last two, and the first keeps each check from running twice.
- Delete its copies.
- Drop its own `TngTech.ArchUnitNET.xUnitV3` reference, which `tests/Directory.Build.props` now adds (NU1504 otherwise).
- Add its `AppLayers.cs`, as the sample's.

The sync PR's CI build fails until then, so the change shows on that PR.

**Update (2026-11-16): the host checks.** `tools/AppTests/Functional` holds them, and `tests/Directory.Build.props` compiles them into every `*.FunctionalTests` project.

- **The app's part of `AppHost`:**
  - `Start(environment, settings, services)` starts the app with its own test database and sign-in, with ValidateScopes and ValidateOnBuild on, and returns it as an `IAppUnderTest`: its `Services`, and `CreateClient(signedIn)`.
  - `AnonymousRoutes` lists the routes that may be called anonymously.
  - `SignedInRoute` (`Route` since 2026-11-27) names a route a signed-in user may GET. The hosting checks send their requests there, since a route with no endpoint would pass a CORS check whatever the app's endpoints allow.
  - `ServesHttpApi` says whether the app serves an HTTP API. `ErrorTests` and `OpenApiTests` skip when it doesn't, as in a Blazor web app with no API of its own, since API-002 and API-003 cover HTTP APIs.
  - The sample's `AppHost.cs` starts it through its `ApiHost`.
- **The checks:**
  - `HealthTests` (OPS-002).
  - `ErrorTests` (API-002): a route that doesn't exist, and an unhandled exception. The exception is thrown by a branch a startup filter adds after the app's pipeline, so it passes through the app's own exception handler.
  - `OpenApiTests` (API-003).
  - `DependencyInjectionTests` (CRF-013), with probe services of its own.
  - `TelemetryTests` (OPS-001) and `ResilienceTests` (OPS-003).
  - `ShutdownTests` (OPS-005).
  - `AuthorizationTests` (SEC-007, SEC-017's since 2026-11-27): the fallback policy, and the anonymous routes against the app's list.
  - `HostingSecurityTests` (SEC-011): host filtering, HSTS, CORS, the Server header and the body cap.
  - The sample's copies of these went (CRF-003). It keeps its own: its database and live checks, its health timeout, its rate limit, its errors and its tokens.
- **Rules:** nine rules gain a gate in apps (`in: [kit, app]`), each for the parts above: API-002, API-003, CRF-013, OPS-001, OPS-002, OPS-003, OPS-005, SEC-007 (SEC-017's since 2026-11-27) and SEC-011.
- **What stays advisory, and why:**
  - **The app's own behavior** (API-004, API-006, API-007, SEC-009, SEC-010, OPS-006), SEC-011's rate limit and `/health`'s database check need the app's own endpoints, data or settings. They're its own tests' to check, as the sample's do, and code review's. GAP-027's check will require the projects.
  - **TST-003 and UI-001:** TST-003 is GAP-027's, and UI-001 is UI-002's. GAP-027 closed with ADR-0099 (2026-11-28).
- **GAP-037 stays open, narrowed** to what a shared check could still take on:
  - the OpenAPI document's checks: API-002's declared errors as Problem Details, API-003's snapshot, and SEC-013's schemas;
  - SEC-008's token rejections that need no app key (an unsigned token, one signed with another key) and its bearer scheme in the document;
  - a second host, such as a web UI beside an API, which the checks don't start.
  - They wait because each needs another hook in the app's part (its document's path and snapshot folder, its Contracts assembly, a second host), and the owner asked for this part to land quickly.
- **Packages:** the checks use OpenTelemetry's and Microsoft.Extensions.Http.Resilience's types. An app's FunctionalTests gets them through its API's ServiceDefaults project (OPS-001). An app without one doesn't build its FunctionalTests until it has one.
- **Proof:** `tools/tests/SharedHostChecks.Tests.ps1` checks that every shared check compiles into the sample's FunctionalTests, which runs them in the kit's CI.
  - **Not verified:** an exported app's FunctionalTests, which would need a whole web app with ServiceDefaults and sign-in. The export copies `tools/AppTests` whole, the path the architecture tests' export test covers.

**An app that already has a FunctionalTests project** has to do two things at its next sync. Its build fails until it adds the part, so the change shows on the sync PR.
- Add its `AppHost.cs`, as the sample's, starting the app through its own host.
- Delete any copies of the sample's tests that the shared checks now run, so none runs twice and the duplicate code check doesn't report them.

**One Architecture.Tests project per app**, as TST-003 says. A second one would compile the same `.kit` files again, and the duplicate code check would report each one as a copy of itself.

**What gets harder:** the shared source must stay within the kit's analyzers and limits in every app. Its tests run in each app's own test run, so a breaking change in it fails every app's CI at its next sync. The sample's CI is the first to see one.

**Update (2026-11-18): CRF-014 split.** ADR-0082 split CRF-014: it keeps Microsoft's encapsulation, gated by the analyzers, and the owner's tightening (state kept valid, a persistence-ignorant domain) is CRF-021. The domain's persistence check named above as CRF-014's now gates CRF-021.

**Update (2026-11-25): the rest of GAP-037.** The owner chose on 2026-11-25 to land it before v0.1.0, as an approved exception to the coming freeze on new checks.

- **Every host:** the app's part of `AppHost` now lists its hosts (`Hosts`), such as an API and a web UI beside it, since TST-003 gives an app one FunctionalTests project, which must start each.
  - Each host is a `HostUnderTest`, with the members the single host had (`Start`, `AnonymousRoutes`, `SignedInRoute`, `ServesHttpApi`), a `Name`, and `ContractAssemblies`, the assemblies its endpoints' types may come from (SEC-013).
  - `EachHost`, an xUnit v3 data attribute, gives every check one row per host, with the host's name first, listed before the run. Each check starts the host its row names. No check can start "the" app, because nothing in the shared source starts one any other way.
  - `EachHostTests` checks that every shared check takes its rows from `EachHost`, and the rows for two hosts. It also refuses an empty list, a repeated name, and a name that can't name a folder, since the name also names the host's snapshot folder.
- **The OpenAPI document's checks**, for each host that serves an HTTP API:
  - `OpenApiTests` (API-003) compares the Development document with `Contract/<host name>/openapi-v1.json` in the FunctionalTests project. On a mismatch it writes `openapi-v1.received.json` beside it, which git ignores. `tests/Directory.Build.props` records the project's folder as `ProjectDirectory` assembly metadata for every `*.FunctionalTests` project; the sample's project file did that before. The sample's snapshot moved to `Contract/Bookmarks.Api/`.
  - `OpenApiDocumentTests` checks that every error the document declares is Problem Details (API-002): a 4xx, a 5xx, a range, and the default response. It also checks the Bearer scheme, and that every operation not on one of the host's anonymous routes requires it and declares 401 and 403 (SEC-008; for a mostly public host, see the 2026-11-27 update). Route constraints are stripped, and a leading slash added, before the two are compared, so an anonymous route can be listed as its RawText, which a group mapped without a leading slash leaves without one (2026-11-27).
  - `ContractTypeTests` (SEC-013) reads the types from ApiExplorer, which the document is made from. Every type an endpoint takes as a body or form, or answers with, must come from the host's `ContractAssemblies` or be a plain .NET type, and so must its generic arguments and array elements. The plain types are a named list: primitives, .NET's own enums, string, decimal, Guid, dates and times, Uri, Nullable, the BCL's collections, ProblemDetails, HttpValidationProblemDetails, form files and collections, and Stream. object, a JSON document and any other framework or library type, such as Identity's IdentityUser, fail: a Contracts type wraps what the endpoint needs. Every described endpoint must declare what it answers on success, a typed 2xx or a 2xx or 3xx in its metadata (typed results or Produces, API-003; an MVC action's [ProducesResponseType]). ApiExplorer gives an endpoint with no response metadata a default 200 without a type, which doesn't count (review 2), and neither does MVC's `[Produces]`, whose 200 only names a content type, or an API convention, which isn't endpoint metadata (review 3). So an untyped IResult can't hide its type. An endpoint that declares a 2xx without a type and still answers with a body is code review's, and an API host must describe at least one endpoint. An endpoint left out of the document (`ExcludeFromDescription`) isn't described, so code review checks it.
    - **Why a list, not Microsoft's signing keys:** review 1 found that the keys pass Identity's and EF Core's types, which can carry a password hash or an entity.
    - **Why types, not schema names:** ASP.NET Core composes the names of generic schemas (`OkOfArrayOfTodo`), and its customization page says those details may change. A name check would fail an app with a generic page type in its Contracts.
    - **Why ApiExplorer:** it's in the shared framework, so the check compiles in every app without the OpenAPI package. It also covers described endpoints mapped in `Program.cs`, which the architecture tests' EndpointTests don't see.
- **SEC-008's token checks:** `TokenTests` sends four callers to the host's signed-in route (its `Route`, and only in a host that signs users in, since 2026-11-27) and expects a 401 Problem that names the Bearer scheme:
  - no token;
  - an unsigned token (`alg: none`);
  - the signed-in client's token with a claim added after it was signed;
  - an RS256 token signed with a new key, with a key id of its own.

  Each is made with the BCL only, from the token the host's signed-in client sends, so none needs the app's key, issuer or audience. The untouched token getting through is the control. A host that serves an HTTP API must send a JWT bearer token from `CreateClient(signedIn: true)`: SEC-008 says an HTTP API takes them. Without one, the check fails rather than skips.
- **The sample** keeps only its own:
  - the create request's limits in the document (SEC-010);
  - no token, an expired token, another issuer and another audience on every bookmarks endpoint, which need its key.

  Its copies of the moved checks went (CRF-003).
- **Rules:** SEC-008 and SEC-013's document part gain a gate in apps. API-002 and API-003 now gate the document's errors and its snapshot in apps too.
- **Proof:** the sample runs every check in the kit's CI. Locally, on 2026-11-25, a broken sample failed the check meant for each break:
  - dropping the bearer document transformer;
  - declaring a bare 404;
  - answering with a list of domain `Bookmark`s;
  - accepting any signature;
  - an endpoint answering with an untyped `IResult`, in the bookmarks group and outside it, with no response metadata at all.
- **Not verified:**
  - a real second host. The sample has one, so only `EachHostTests` shows the rows for two.
  - an exported app's FunctionalTests, for the reason the first host-checks update gives.
- **GAP-037 closed.** What stays with an app's own tests is there by design: its own endpoints, data and settings, and tokens only its key can sign.

**An app that already has a FunctionalTests project** has to do these at its next sync. Its build fails until it does the first two.
- Turn its `AppHost.cs` into a `Hosts` list of `HostUnderTest`s, as the sample's.
- Name each host's `ContractAssemblies`.
- Move its snapshot, if it kept one, to `Contract/<host name>/openapi-v1.json`, and drop its own `ProjectDirectory` metadata item, which `tests/Directory.Build.props` now adds.

**Update (2026-11-25): the hosting part.** `tools/AppTests/Hosting` holds `ProjectFolder`, which `tests/Directory.Build.props` compiles into every `*.FunctionalTests` and `*.E2E.Tests` project, the ones that host the app. A `WebApplicationFactory` sets its content root with `ProjectFolder.Find(AppContext.BaseDirectory, <the app's assembly name>)`: the nearest `src/<assembly name>` folder above the tests. It replaces a path relative to the solution, which holds in one repo's layout only: the kit's fresh-app jobs (ADR-0095) found that the sample's and the web UI fixture's factories, which named `sample/src` and `fixtures/WebUi/src`, failed every hosted test in an app made from the kit. It assumes ADR-0032's layout, each project in `src/<its assembly name>`; an app that names a project's folder otherwise gets a `DirectoryNotFoundException` naming the project, and passes its own path instead.

**Update (2026-11-27): SEC-007 retired; its checks are SEC-017's, where SEC-017 applies.** The owner retired SEC-007, which asked for a fallback policy in every app. SEC-017 asks for one only "for a server-side app where most or all endpoints require authentication". So each `HostUnderTest` gains `MostEndpointsRequireSignIn`, and the lists above that name SEC-007 for `AuthorizationTests` now mean SEC-017.

- `AuthorizationTests` skip, with a reason (`AppHost.MostEndpointsArePublic`), for a host whose endpoints are mostly public, such as a public website.
- `OpenApiDocumentTests`' bearer check keeps SEC-008's part either way. For a host whose endpoints mostly require sign-in, every operation not on its anonymous routes must require the Bearer scheme and declare 401 and 403, as before. For a mostly public host, only the operations whose endpoints require authorization (`[Authorize]`, a policy or `IAuthorizationRequirementData` metadata, and no AllowAnonymous) must, and the Bearer scheme must be declared only when there is one. Skipping it would drop SEC-008's document check from a public API with a few signed-in endpoints, which SEC-017's condition doesn't touch.
- `HealthTests` and `OpenApiTests` check the anonymous probes and Development document for OPS-002 and API-003, not for SEC-017.
- **An app that already has a FunctionalTests project** adds the member to each host at its next sync. Its build fails until it does (an abstract member with no override), so the change shows on the sync PR. It answers `true` when most or all of the host's endpoints require a signed-in user, as the sample's API does, and `false` otherwise.
- **Proof:** `tools/tests/SharedHostChecks.Tests.ps1` runs these checks against a public fixture site. Its signed-in endpoints are a group mapped without a leading slash, with an any-method endpoint and an anonymous one inside it, and an endpoint protected by requirement metadata alone. There, the fallback checks skip; the document check passes when the signed-in operations require the Bearer scheme, and when the document describes only public operations with no scheme, and fails, naming each, when they don't; declared as signed-in, the fallback check fails, and the document check holds every operation but the anonymous routes, the group's slashless one included. MVC's global `AuthorizeFilter` isn't endpoint metadata, so the check doesn't see it; code review does.

**Update (2026-11-27): a host that signs nobody in.** `TokenTests` (SEC-008) skipped only for a host that serves no HTTP API, and every host had to name a `SignedInRoute`. A host that signs nobody in, such as a public website or a public read-only API, had no way to say so, and failed the token checks, which expect a missing or bad token to get a 401. The owner, 2026-11-27: fix the gap, and keep SEC-008's and SEC-017's shared checks failing while those rules are proposed (ADR-0089).

- **`SignsUsersIn`**, a new member of `HostUnderTest`, says whether the host signs users in at all. It's stated, not inferred from the host's endpoints or settings, like `ServesHttpApi` and `MostEndpointsRequireSignIn`.
  - When it's false, both `TokenTests` checks skip, with a reason (`AppHost.NoSignIn`), and `CreateClient` gives an anonymous client whichever it's asked for.
  - When it's true, they run as before: a host that lets an unsigned, changed or untrusted token through, or answers a missing one with anything but a 401 Problem, fails.
  - **The statement is checked** (review 1), since a host that does sign users in could otherwise say it doesn't and skip the checks it needs. When it's false, `AHostThatSignsNobodyInHasNoAuthenticationOrProtectedEndpoint` starts the host in Production, as the token checks do, and fails if:
    - the host also says most of its endpoints require sign-in;
    - any of its endpoints requires authorization (`[Authorize]`, a policy or requirement metadata, and no AllowAnonymous), naming each;
    - it has an authentication scheme, naming each (review 2). A host protected only by a fallback policy, as SEC-017 sets one and the sample does, or by MVC's global `AuthorizeFilter`, shows nothing in its endpoints' metadata, but nobody can pass either without a scheme.
  - **What it doesn't see** (review 3): sign-in done outside ASP.NET Core's authentication handlers, such as middleware that sets `HttpContext.User` from a header, or an API key checked in an endpoint filter, and a scheme added through `IAuthenticationSchemeProvider` rather than `AddAuthentication`, at startup or later. Such a host has no scheme in `AuthenticationOptions` and no authorization metadata. SEC-008 asks for an ADR before any scheme other than JWT bearer tokens, and code review checks it.
- **`Route`** replaces `SignedInRoute`: a route of one of the host's own endpoints that its client may GET. The hosting checks (SEC-011) send their requests there, whether or not the host signs anyone in. In a host that serves an HTTP API and signs users in, it must need a signed-in user, since the token checks send their tokens there and expect a 401 without a valid one.
- **An app that already has a FunctionalTests project** does two things to each host at its next sync. Its build fails until it does (an abstract member with no override, and an override of a member that's gone), so the change shows on the sync PR.
  - Rename `SignedInRoute` to `Route`.
  - Add `SignsUsersIn`: `true` when users sign in to the host, as the sample's API does, and `false` otherwise.
- **Proof:** `tools/tests/SharedHostChecks.Tests.ps1` runs `TokenTests` against the fixture site. As a public website that signs nobody in, all five skip, with the reason, and the check of the statement passes. Said to sign nobody in while it has signed-in endpoints, while saying most endpoints require sign-in, or while a fallback policy and a scheme protect its pages, the site fails that check. As a site that signs users in, with a sign-in that doesn't check signatures, the checks fail for the unsigned token, the changed one and the one signed with a new key, each answered with a 200, while the control and the missing token pass.

## Pillars affected

- **Reliability and Operational Excellence:** an app gets the kit's architecture gates from its first Architecture.Tests project, in its own `dotnet test`, and keeps them current through the sync.
- **Security:** SEC-013's endpoint check now runs in every app, so a domain type can't leak through an endpoint class unseen; since the 2026-11-25 update, ContractTypeTests checks every endpoint's types, wherever it's mapped, and TokenTests that an HTTP API refuses an unsigned, changed or untrusted token.
- **Cost Optimization:** free; the tests take about a second.
- **Performance Efficiency:** not affected.

## Sources

- owner, 2026-11-16 ("Finish the free gaps")
- owner, 2026-11-25 (GAP-037 before v0.1.0, an exception to the freeze on new checks)
- https://learn.microsoft.com/aspnet/core/fundamentals/openapi/customize-openapi#customize-schema-reuse, retrieved 2026-11-25
- https://learn.microsoft.com/en-us/visualstudio/msbuild/customize-by-directory, retrieved 2026-11-16
- https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/keywords/partial-member, retrieved 2026-11-16
- https://learn.microsoft.com/en-us/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures, retrieved 2026-11-07
