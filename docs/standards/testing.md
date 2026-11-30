---
topic: testing
rules:
  - id: TST-001
    statement: "Write the test first: commit it failing on an assertion (red), then commit the change that makes the full suite pass (green), then refactor on green."
    why: "The owner is \"a true believer in TDD\"; a test seen failing for the right reason proves it tests something."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Write the test first: it fails, then the code under test makes it pass"
        by: owner
        words: "When I am working in my manual workflow, I will write unit tests (at least) and often other type of test (integration, functional, system, UI, etc.) before even starting the code that those tests will exercise... They fail initially, then I write the code under test until the tests turn green (pass)."
        said: "2026-10-26, claude.ai 'Automated stock trading software plan'"
      - part: "Commit the red test and the green change separately, the red failing on an assertion, the green passing the full suite, then refactor on green (Canon TDD, ADR-0018)"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-10-26", "ADR-0018"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: kit-checks.reusable.yml runs tools/Test-RedGreenOrder.ps1, which checks the order of commits marked red or green"
      - kind: gate
        in: [app]
        how: "ci: app-checks.reusable.yml runs tools/Test-RedGreenOrder.ps1 the same way"
      - kind: advisory
        in: [kit, app]
        how: "a change committed with no marker, and a red that crashed instead of failing an assertion, still pass, so test-first itself is advisory"
    scope: core
    paths: ["**"]
  - id: TST-002
    statement: "Every plan includes a test list; turn one item at a time into a failing test, never the whole list up front."
    why: "Canon TDD: converting the whole list first locks in early design choices that later tests show were wrong. An agent took the test list from Kent Beck's Canon TDD and made it a step of every plan (brief D18, ADR-0018), and the owner approved it with the brief."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Turn one item of a test list at a time into a failing test, never the whole list up front (Kent Beck's Canon TDD, brief D18)"
        by: agent
        approved: "2026-11-02, PR 2"
      - part: "Every plan includes the test list"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["ADR-0018"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the start-work and plan-checklist skills require a test list, and start-work's plan review checks the plan has one before any code; no tool can judge a plan"
    scope: core
    paths: ["**"]
  - id: TST-003
    statement: "Each part of an app gets the test kinds in the brief's test matrix (unit, integration, functional, UI, architecture, contract, mutation), in one test project per production project plus the shared IntegrationTests, FunctionalTests, E2E.Tests and Architecture.Tests projects."
    why: "The owner wants complete coverage of all test types, to the extent that is best practice. An agent wrote the matrix of kinds for each part and the project layout (brief section 6.7), and the owner approved them with the brief and asked for a check that an app has its test projects."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Each part of an app gets every kind of test, to the extent that's best practice"
        by: owner
        words: "I want complete coverage of all test types (to the extent that is considered best practice/standard/convention)."
        said: "2026-10-25, StarCitizenCcuTool session 7d44c7a2"
      - part: "The kinds include unit, integration, functional and UI tests"
        by: owner
        words: "we are ensuring that the solution is covered by unit, integration, functional, UI, etc. tests, right? Load testing would be desirable as well!"
        said: "2026-11-11, kit session 90a76337"
      - part: "Mutation and architecture tests among the kinds"
        by: agent
        approved: "2026-10-26, claude.ai 'Automated stock trading software plan'"
        words: "As long as they don't introduce too much overhead- I'd be interested in trying them out!"
      - part: "Which kinds each part gets (the brief's test matrix), contract tests among them"
        by: agent
        approved: "2026-11-02, PR 2"
      - part: "One test project per production project plus the shared IntegrationTests, FunctionalTests, E2E.Tests and Architecture.Tests projects"
        by: agent
        approved: "2026-11-11, kit session 90a76337"
        words: "Can we make something check that an app actually has each of those test projects (and the necessary tests)?"
    sources: ["owner, 2026-10-25", "owner, 2026-10-26", "owner, 2026-11-11", "ADR-0058"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: the sample's unit, integration, functional, contract and architecture test projects, and the web UI fixture's E2E tests (fixtures/WebUi), run in dotnet-ci.reusable.yml, inside the pinned Playwright image when a project uses Playwright (tools/Invoke-WithPlaywrightImage.ps1, ADR-0061); mutation testing runs nightly in mutation.reusable.yml (ADR-0039)"
      - kind: advisory
        in: [kit, app]
        how: "the rest: UI tests apply only to apps with a UI, and a production project without its own test project (the sample's Contracts, Infrastructure, Api) is covered by the shared IntegrationTests and FunctionalTests"
      - kind: gate
        in: [kit, app]
        how: "ci: dotnet-ci.reusable.yml runs tools/Test-TestMatrix.ps1, which fails on a production project without the test projects its part needs, read from its name's last segment as the shared architecture tests read it: a .Domain its own <name>.Tests, an .Application its own and a *.FunctionalTests, an .Infrastructure a *.IntegrationTests, an .Api, .Presentation, .Contracts or .ServiceDefaults a *.FunctionalTests, an Aspire .AppHost nothing of its own, a web UI (its own .razor or .cshtml files) a *.E2E.Tests, a project of no part (a tool, a worker, a library) its own <name>.Tests, and a solution with a layered project a *.Architecture.Tests; it judges no test, benchmarks, UI or non-C# project (tools/tests/Test-TestMatrix.Tests.ps1, ADR-0099)"
      - kind: advisory
        in: [kit, app]
        how: "what the check can't see: bUnit tests for a component with logic of its own, a web UI host's FunctionalTests (GAP-052), which module a shared test project covers (the coverage gate fails a production project no test loads, TST-004), and whether a test project holds tests of its kind; code review checks them"
    scope: core
    paths: ["**/*.csproj", "**/*Tests*/**"]
  - id: TST-004
    statement: "Coverage gates: 100% line coverage for pure domain assemblies, 95% for application assemblies, 90% overall; mutation score 85% (nightly)."
    why: "An agent proposed these thresholds, first in one project's plan and then as kit defaults, and the owner ratified them on 2026-11-04. Microsoft warns that a high coverage goal can be counterproductive; the agent recommended keeping these on purpose, for the full rigor the brief sets (brief §2), and the owner agreed (2026-11-13). The mutation score checks that the tests catch wrong code, not just run it."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Line coverage minimums: 100% for pure domain assemblies, 95% for application assemblies, 90% overall"
        by: agent
        approved: "2026-11-04, kit session 90a76337, his answer to the agent's question whether to ratify the coverage gate"
      - part: "Mutation score 85%, nightly"
        by: agent
        approved: "2026-11-04, kit session 90a76337, the same answer"
      - part: "Keep the numbers over Microsoft's warning against an overly ambitious coverage goal"
        by: agent
        approved: "2026-11-13, kit session 90a76337"
        words: "Yes to both"
    sources: ["owner, 2026-11-01", "owner, 2026-11-04", "ADR-0039", "owner, 2026-11-12", "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Setting an overly ambitious code coverage percentage goal can be counterproductive."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Test-CoverageGate.ps1 in dotnet-ci.reusable.yml fails a build below the line-coverage minimums, leaving out test and benchmarks projects (tools/tests/Test-CoverageGate.Tests.ps1, ADR-0062)"
      - kind: advisory
        in: [kit, app]
        how: "mutation.reusable.yml runs Stryker.NET nightly and fails below a mutation score of 85% (ADR-0039, tools/tests/MutationCi.Tests.ps1); it isn't a required check, so a low score shows as a failed nightly run, not a blocked pull request"
    scope: core
    paths: ["**/*Tests*/**"]
  - id: TST-005
    statement: "Use the kit's test toolset: in the kit, the tools templates/app-intake.json lists for each test type (TST-007 keeps that list); in an app, the ones its docs/app-profile.md chose from it. A different tool needs an ADR."
    why: "One toolset, listed in one place. Agents picked most of its tools and the owner approved them; he asked for Playwright over Selenium himself. FluentAssertions is swapped for AwesomeAssertions in commercial repos (ADR-0004), and Locust is the free default for load tests (ADR-0057)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Playwright, not Selenium, for browser tests"
        by: owner
        words: "I would much prefer the use of Playwright over Selenium at this point."
        said: "2026-10-24, claude.ai 'Star Citizen CCU chain planning'"
      - part: "The toolset's other tools (xUnit, Moq, FluentAssertions, Bogus, bUnit, Testcontainers, ArchUnitNET, FsCheck, Stryker, WireMock.Net, Respawn, axe, BenchmarkDotNet and the rest)"
        by: agent
        approved: "2026-11-02, PR 2"
      - part: "Locust as the free default for load tests"
        by: agent
        approved: "2026-11-12, kit session 90a76337"
        words: "Okay, sounds good. Go with that."
      - part: "An app uses the tools its docs/app-profile.md chose from the kit's list"
        by: agent
        approved: "2026-11-11, kit session 90a76337"
        words: "I think that sounds okay. Let's roll with that for now."
      - part: "The list lives in templates/app-intake.json, which TST-005 points to"
        by: agent
        approved: "2026-11-13, kit session 90a76337"
        words: "Yes to both"
      - part: "A different tool needs an ADR"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["ADR-0003", "ADR-0057", "ADR-0058", "owner, 2026-10-24"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "no check stops a project from adding another test package; central package management keeps versions in one reviewed file, where code review checks for the ADR. (tools/tests/KitIntake.Tests.ps1 checks the intake list is complete, which is TST-007's gate, not this rule's)"
    scope: core
    paths: ["Directory.Packages.props", "**/*.csproj"]
  - id: TST-006
    statement: "Every kit script and check has Pester tests, written first."
    why: "Scripts are code. An agent applied the owner's test-first rule (TST-001) to the kit's own scripts and checks (ADR-0011), and the owner approved it with the brief."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Every kit script and check has Pester tests, written first"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-11-01", "ADR-0011"]
    enforcement:
      - kind: advisory
        in: [kit]
        how: "CI runs every Pester test (kit-checks.reusable.yml), but no check shows that each script has tests or that they were written first"
    scope: core
    paths: ["tools/**"]
  - id: TST-007
    statement: "The kit's list of test tools lives only in templates/app-intake.json: each kind of test, its tools, each tool's license and its cost label (Free, Free tier or Paid, with the price, its source and the date checked unless Free); every default is Free, or free for a non-commercial app (FluentAssertions 8, ADR-0004; ARC-012, the cost rule), and anything else that names test tools is checked against it or points to it."
    why: "One source for the tools the new-app intake offers and the standard names (CRF-003); the owner wants paid options listed with their price beside a free default."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["owner, 2026-11-11", "ADR-0058"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "check: tools/tests/KitIntake.Tests.ps1 fails when a tool TST-005 or ADR-0003 names is missing from the list, when a tool has no license or cost label, when a non-Free one has no price, source or date, or when a default is neither Free nor free for a non-commercial app; while this rule is a should, a failed check of the list is a warning (its Pester tag, Invoke-KitTests.ps1, ADR-0090 decision 13), and the check of labels and prices still fails, since ARC-012, a must, enforces it too"
    scope: core
    paths: ["templates/app-intake.json", "docs/standards/testing.md"]
  - id: TST-008
    statement: "A check fails an app's build when a production project lacks the test projects TST-003's matrix requires for it."
    why: "TST-003 is advisory for apps: nothing notices a project without its tests until code review does. Retired 2026-11-13: the planned check is TST-003's enforcement, not a rule of its own (rules audit, D6)."
    layer: owner
    basis: preference
    status: retired
    sources: ["owner, 2026-11-11", "ADR-0058"]
    enforcement:
      - kind: advisory
        in: [app]
        how: "not built yet; it waits for ARC-009, which settles which projects an app has, to be accepted (scorecard GAP-027)"
    scope: core
    paths: ["**/*.csproj", "**/*Tests*/**"]
  - id: TST-009
    statement: "Each hot path gets a benchmark, and each app with an HTTP endpoint a load test, each with a budget kept beside it (benchmark-budget.json, load-budget.json) and checked by the kit's shared performance workflow; the tools are the intake's defaults for the performance and load kinds of test (TST-007)."
    why: "A budget is a requirement only when something checks it; shared runners vary, so the check runs off the required path, with exact allocation budgets and time budgets that leave room for the runner (ADR-0062)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["owner, 2026-11-11", "ADR-0057", "ADR-0062"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "performance.reusable.yml runs every *.Benchmarks project and the load test the caller names, and fails over budget through tools/Test-BenchmarkBudget.ps1 and tools/Test-LoadBudget.ps1 (tools/tests/Performance.Tests.ps1 and both scripts' tests), nightly and on demand, and on every kit pull request; it's never a required check, so a red run is a finding to answer, not a blocked merge (ADR-0062)"
      - kind: advisory
        in: [kit, app]
        how: "which paths are hot and whether an app has its load test"
    scope: core
    paths: ["**/*.Benchmarks/**", "**/tests/load/**", "**/benchmark-budget.json", "**/load-budget.json"]
  - id: TST-010
    statement: "A test's name should consist of three parts, the name of the method being tested, the scenario under which it's tested, and the expected behavior when the scenario is invoked. Try to include only one Act task per test. Avoid manual string concatenation and logical conditions (if, while, for, switch) in unit tests, and avoid magic strings: assign hard-coded values to constants. A unit test's input should be the simplest information needed to verify the behavior under test. Try not to introduce dependencies on infrastructure into unit tests; they should be reserved for integration tests. To keep test-specific setup visible, create the objects a test needs in the test or call a helper method from it, in preference to Setup and Teardown attributes when tests have different setup requirements; common per-test setup can still be appropriate when every test in a class needs the same initialization, and for synchronous initialization, prefer the constructor. In most cases you don't need to test a private method: write the tests against the public method that calls it. A unit test must have full control of the system under test, so where production code calls static references (for example, DateTime.Now), you need to introduce a seam into the production code."
    why: "Tests that don't depend on outside state or hide logic can be trusted, and a name that says the method, the scenario and the expected behavior says what failed. TST-011 holds the kit's additions: names without underscores, and shared setup in a helper method rather than a constructor."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "The name of your test should consist of three parts:"
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Name of the method being tested"
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Scenario under which the method is being tested"
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Expected behavior when the scenario is invoked"
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "When you write your tests, try to include only one Act task per test."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "When you write your unit tests, avoid manual string concatenation, logical conditions, such as if, while, for, and switch, and other conditions."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Avoid magic strings"
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Rather than using magic strings, assign any hard-coded values to constants."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "The input for a unit test should be the simplest information needed to verify the behavior you're currently testing."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Try not to introduce dependencies on infrastructure when writing unit tests. The dependencies make the tests slow and brittle and should be reserved for integration tests."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "To keep test-specific setup visible, create the objects you need in each test method or call a helper method from the test. Prefer this approach over Setup and Teardown attributes when tests have different setup requirements:"
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "Common per-test setup can still be appropriate when every test in a class needs the same initialization."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "For synchronous initialization, prefer the constructor."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "In most cases, you don't need to test a private method in your code."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "When you encounter a private method, locate the public method that calls the private method, and write your tests against the public method."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "One principle of a unit test is that it must have full control of the system under test."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "However, this principle can be problematic when production code includes calls to static references (for example, DateTime.Now)."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-17"
        text: "To solve these problems, you need to introduce a seam into your production code."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "no analyzer checks a test's shape; code review checks, the nightly mutation score (TST-004) exposes tests that assert too little, and the tdd-cycle skill names these practices"
    paths: ["**/*Tests*/**"]
  - id: TST-011
    statement: "The kit's additions to its unit tests, beyond Microsoft's best practices (TST-010, TST-013): write each test name in the three parts TST-010 recommends, the method, the scenario and the expected behavior, without underscores (AddRejectsAMissingRequestByName); arrange, act and assert in every test, as TST-013 recommends; keep try out of a test; shared setup is a helper method, not a constructor every test runs, even when every test needs the same initialization (this departs from TST-010's \"for synchronous initialization, prefer the constructor\": the kit's tests don't); and bring time, randomness and other outside state in through seams, TimeProvider for the clock (TST-010 asks for a seam where production code calls static references such as DateTime.Now)."
    why: "The kit keeps names without underscores, an agent's recommendation the owner accepted (2026-11-09) and what CA1707 asks of every name, in place of Microsoft's Method_Scenario_ExpectedBehavior; the other points tighten TST-010 in the same spirit, so a test reads the same in every repo. Shared setup in a helper method, not a constructor every test runs, is an agent's wording the owner accepted before the rule was split (2026-11-13), and goes further than Microsoft's page, which prefers the constructor for synchronous initialization that every test in a class needs. Microsoft's page recommends arrange, act and assert (TST-013), the three-part names and a seam for static references such as the clock (TST-010); the kit makes each of them a must in every test."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Test names written without underscores"
        by: agent
        approved: "2026-11-09, kit session 90a76337"
        words: "For everything except the 3 replies here, I accept your recommendations..."
      - part: "Every test name in the three parts TST-010 recommends, and arrange, act and assert in every test, as TST-013 recommends"
        by: agent
        approved: "2026-11-13, kit session 90a76337"
        words: "Yes to both"
      - part: "Keep try out of a test"
        by: agent
        approved: "2026-11-13, kit session 90a76337"
        words: "Yes to both"
      - part: "Shared setup is a helper method, not a constructor every test runs"
        by: agent
        approved: "2026-11-13, kit session 90a76337"
        words: "Yes to both"
      - part: "Time, randomness and other outside state come in through seams in every test, TimeProvider for the clock"
        by: agent
        approved: "2026-11-13, kit session 90a76337"
        words: "Yes to both"
    sources: ["owner, 2026-11-09", "owner, 2026-11-12"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "no analyzer checks a test's shape; code review checks, and ARC-008's ban gates the clock"
    scope: core
    paths: ["**/*Tests*/**"]
  - id: TST-012
    statement: "Avoid ordering unit tests: it's best practice, and ideally the order in which they run should not matter."
    why: "Tests that depend on each other fail for reasons the failing test doesn't show, and can't run alone or in parallel."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/dotnet/core/testing/order-unit-tests, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/core/testing/order-unit-tests"
        retrieved: "2026-11-17"
        text: "Ideally, the order in which unit tests run should not matter, and it is best practice to avoid ordering unit tests."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that no test relies on another's side effects or on run order"
    paths: ["**/*Tests*/**"]
  - id: TST-013
    statement: "Arrange your tests: the \"Arrange, Act, Assert\" pattern is a common approach for writing unit tests, and when you follow it, you can clearly separate what is being tested from the Arrange and Assert tasks."
    why: "The pattern also helps to reduce the chance for assertions to mix with the code in the Act task, and readability is one of the most important aspects of a unit test. TST-011 makes the pattern a must in the kit's tests, among its other additions."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-29"
        text: "Arrange your tests"
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-29"
        text: "The \"Arrange, Act, Assert\" pattern is a common approach for writing unit tests."
      - source: "https://learn.microsoft.com/dotnet/core/testing/unit-testing-best-practices"
        retrieved: "2026-11-29"
        text: "When you follow the pattern, you can clearly separate what is being tested from the Arrange and Assert tasks."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review"
    paths: ["**/*Tests*/**"]
---

# Testing

Test-first at every level (ADR-0018). The test matrix in brief §6.7 sets which kinds of test each part of an app gets. "Acceptance test" names a purpose, not a kind of test: a test written from a requirement, usually at the functional or UI level. It's tagged with its requirement rather than given its own folder.

## Test tools

`templates/app-intake.json` lists each kind of test (the brief's matrix, plus load tests) with what it checks, when it runs, and its tools, each with its license and its cost label: Free, Free tier or Paid, with the price, its source and the date it was checked (TST-007, ADR-0058). The defaults are free: FluentAssertions 8 is free only for a non-commercial app, and a commercial one swaps it for AwesomeAssertions (ADR-0004). Paid tools stay on the list, labelled. The new-app skill shows this list on its test tools card, and each app records its choice in `docs/app-profile.md`. Load tests run Locust by default, in GitHub Actions; JMeter suits heavy database or queue load, and Azure Load Testing and NBomber are paid (ADR-0057).

## Shared tests

Some rules hold in every app the same way: layers depend only inward (ARC-001, CRF-006), shared libraries reference no UI or platform package (ARC-003), the domain references no persistence library (CRF-021), endpoints use no domain type (SEC-013), and namespaces form no cycle (CRF-007). The kit writes their tests once, in `tools/AppTests/Architecture`, and `tests/Directory.Build.props` (the sample's `sample/Directory.Build.props` in the kit) compiles them into every `*.Architecture.Tests` project, from `.kit/tools/AppTests` in an app (ADR-0081). The project names the app's assemblies by layer in its own part of `AppLayers`, and doesn't build until it does; a test fails when a project whose name ends in a layer (`.Domain`, `.Contracts`, `.Application`, `.Infrastructure`, `.Api`, `.Web`, `.Presentation`) that the tests reference is left out. A layer an app doesn't have is an empty list, and its tests skip. The endpoint check looks for classes named `...Endpoints` or `...Controller`, and in an API (an assembly named `.Api`) it fails when it finds none. The kit's sample runs the same tests, so the kit's CI proves them. An app with a layered project and no Architecture.Tests project fails TST-003's test matrix check, `tools/Test-TestMatrix.ps1` (ADR-0099), and so does one whose API, application, contracts or service defaults project has no FunctionalTests project; a web UI host needs none yet (GAP-052).

Some host settings hold in every app the same way too: the health endpoints (OPS-002), Problem Details for a route that doesn't exist and for an unhandled exception (API-002), the OpenAPI document in Development only and its committed snapshot (API-003), the errors the document declares as Problem Details (API-002), its bearer scheme and the 401 for a missing, unsigned, changed or untrusted token (SEC-008), only Contracts types in and out of an endpoint (SEC-013), the container's validation (CRF-013), telemetry (OPS-001), the resilience handler (OPS-003), the shutdown timeout (OPS-005), sign-in required by default in a host where most or all endpoints need it (SEC-017), and host filtering, HSTS, CORS and Kestrel's limits (SEC-011). Their checks are in `tools/AppTests/Functional`, which `tests/Directory.Build.props` compiles into every `*.FunctionalTests` project (ADR-0081). The project lists the app's hosts, such as its API and a web UI beside it, in its own part of `AppHost` (`Hosts`), and every check runs once for each, with the host's name in its row. Each host is a `HostUnderTest` with a `Name` of its own (letters, digits, `.`, `-` and `_`, since it also names the snapshot's folder): `Start` starts it with its test database and sign-in and returns it running, whose `CreateClient(signedIn)` gives a signed-in or anonymous client, the signed-in one with a JWT bearer token when the host serves an HTTP API and signs users in (SEC-008); `AnonymousRoutes` lists the routes that may be called without signing in; `Route` names a route of one of its own endpoints that its client may GET, which the hosting and token checks send their requests to, and which needs a signed-in user in a host that serves an HTTP API and signs users in; `ServesHttpApi` says whether it serves an HTTP API, so a Blazor web app with no API of its own skips the API's checks; `SignsUsersIn` says whether it signs users in at all, so a public website or a public read-only API skips the token checks, and its `CreateClient` gives an anonymous client either way, while a check fails a host that says so but has an authentication scheme or endpoints that require authorization, or also says most of its endpoints require sign-in; `MostEndpointsRequireSignIn` says whether most or all of its endpoints require a signed-in user, since SEC-017 asks for a fallback policy only then, so in a public website the fallback checks skip and the document check looks only at the operations whose endpoints require authorization; and `ContractAssemblies` names the assemblies its endpoints' types may come from, besides plain .NET types such as a Guid or a list. The snapshot is `Contract/<host name>/openapi-v1.json` in the FunctionalTests project: a change writes `openapi-v1.received.json` beside it, which git ignores, to review and copy over the snapshot. The sample's `AppHost.cs` lists its API, started through its own `ApiHost`. Rules about the app's own endpoints, data and settings, such as paging (API-004), validation (API-006, SEC-010), each user's data (SEC-009) and its rate limit, stay with the app's own tests, which the sample's show, and so do tokens that only the app's key can sign: an expired one, or one from another issuer or for another API.

## Coverage

`dotnet test --coverage --coverage-output-format cobertura --results-directory <dir>` writes one Cobertura report per test project (Microsoft.Testing.Extensions.CodeCoverage, on Microsoft Testing Platform via `global.json`). `./tools/Test-CoverageGate.ps1 -Path <dir>` merges them and applies TST-004. It leaves out test assemblies, benchmarks assemblies (`*.Benchmarks`, ADR-0062) and generated files (`*.g.cs`, `*.generated.cs`, anything under `obj/`), and it fails when it finds no report. Given the solution, it also fails for any production project no test loads, except a UI project (a MAUI or desktop project, found by `tools/Get-UiProject.ps1`), which it exempts and names: its logic lives in libraries the gate counts (ARC-010, ADR-0059).

## Mutation testing

`.github/workflows/mutation.yml` runs Stryker.NET nightly with the kit's `.config/stryker-config.json` and fails below a mutation score of 85% (TST-004, ADR-0039). Then `Test-MutationReport.ps1` checks that every kill came from a test that reached the mutant, so a test that fails whatever is mutated can't fake a high score. Each run that gets as far as a report uploads it as a `mutation-report` artifact, which lists each surviving mutant.

An app needs no Stryker install, config file or tool manifest of its own: the shared workflow reads the version and settings from the kit at its pinned commit. The report artifact shows each survivor's line and change, which is what a local run would show, so apps get no local setup until one is needed (YAGNI). The kit itself has a tool manifest for working on the kit's own settings (the kit's [AGENTS.md](https://github.com/DerekFoulk/dotnet-agent-kit/blob/main/AGENTS.md#commands), Commands).

**API tests set the API's content root themselves.** `WebApplicationFactory` looks the API's folder up in `MvcTestingAppManifest.json` by the API assembly's full name. Stryker compiles from a design-time build, which MinVer (SUP-006) skips, so Stryker's API has a different version, the lookup fails, and every API test fails under Stryker. Give the app's factory a `ConfigureWebHost` override that calls `builder.UseSolutionRelativeContentRoot(...)` with the API project's path from the solution folder, and a test that the API still starts when the content root it's given is wrong. The kit's sample does both: [`ApiFactory.cs`](https://github.com/DerekFoulk/dotnet-agent-kit/blob/main/sample/tests/Bookmarks.FunctionalTests/ApiFactory.cs) and [`ContentRootTests.cs`](https://github.com/DerekFoulk/dotnet-agent-kit/blob/main/sample/tests/Bookmarks.FunctionalTests/ContentRootTests.cs).

## Browser and accessibility tests

An app with a web UI (Blazor, Razor) tests it in a real browser from its `E2E.Tests` project (TST-003), with Playwright for .NET and Deque's axe for Playwright (ADR-0003, ADR-0061). Every page gets a test that opens it, checks it loaded and runs axe's WCAG 2.2 level A and AA rules (UI-002); `docs/standards/ui.md` says what axe checks and what stays with a person. The kit's web UI fixture, [`fixtures/WebUi`](https://github.com/DerekFoulk/dotnet-agent-kit/tree/main/fixtures/WebUi), is the pattern to copy:

- **Hosting:** the test project references the web project and hosts it with `WebApplicationFactory` on Kestrel, so a browser can reach it: `UseKestrel()` in the factory's constructor, an `IStartupFilter` registered in `ConfigureWebHost` that sets the server's address to `http://127.0.0.1:0` with `PreferHostingUrls` (the fixture's `LoopbackAddressFilter`), then `StartServer()`, and the address from `ClientOptions.BaseAddress` (.NET 10). Port 0 lets the system pick a free port: Kestrel's default, 5000, would clash when two factories run at once, as test classes, test projects and Stryker's runners do. `PreferHostingUrls` makes that address win over any endpoint the app configures for itself, in `appsettings.json` or code, so no test binds a fixed port. A startup filter runs on the app's own thread, before Kestrel binds. Don't use `UseKestrel(0)`: in .NET 10 it sets the address after the app has built its host, while the app's `Program` starts Kestrel on a thread of its own, so it fails now and then with "IServerAddressesFeature.Addresses cannot be modified after the server has started" (dotnet/aspnetcore#67340). ASP.NET Core moved `UseKestrel(port)` to the same kind of startup filter after .NET 10 (dotnet/aspnetcore#70520). The fixture's `AppFactoryTests` makes Kestrel bind first every time, and gives the app an endpoint of its own, to prove both. Like the sample's API factory, it sets the content root relative to the solution, and a test checks the app still starts when the factory's own lookup goes wrong (see "Mutation testing" above). An app with an Aspire AppHost can start the whole app with Aspire testing instead (`templates/app-intake.json`).
- **One browser per test:** each test starts the app, a headless Chromium and a fresh browser context, and disposes them, so no test sees another's cookies or focus. That costs about a second a test; xUnit needs public test classes, and a shared fixture type they take in their constructor would have to be public too, which CA1515 rejects in a test project.
- **Waiting:** Playwright's `Expect(...)` assertions and locators wait for the page by themselves; never sleep.
- **Pages behind sign-in:** the factory signs the browser in with a test authentication scheme, as Microsoft's "Integration tests in ASP.NET Core" page shows, never through the real identity provider.
- **Components:** a Razor component with logic of its own gets bUnit tests (the intake's Functional kind), which run in milliseconds and need no browser; Microsoft's "Test Razor components" page says which to use when. The fixture has no such component, so it has no bUnit project. Keep logic in `.razor.cs` files or plain classes rather than `@code` blocks: the code shape and duplicate code checks and Stryker don't read code in `.razor` files (`docs/standards/craft.md`).
- **Interactive render modes:** the server prerenders an interactive page (Server, WebAssembly or Auto), so its buttons show before the component is interactive, and a click made then is lost. Render each control that needs .NET `disabled` until the component is interactive: `disabled="@(!RendererInfo.IsInteractive)"`, as Microsoft's render modes page shows. A person can't press it too early either. In the test, assert the control is enabled before you click it: `await Expect(button).ToBeEnabledAsync();`. Playwright's click waits for that anyway; the assertion says why it matters. Then assert the result with `Expect(...)`, which waits for the circuit's update. The fixture's `/interactive` page (Interactive Server) and `InteractiveTests` show it. A second test there checks that the prerendered HTML sends the button disabled, since without that the click test only fails now and then. Announce a result that changes with `role="status"` (UI-001).

**In CI.** `dotnet-ci.reusable.yml` runs the E2E tests in its "Test with coverage" step, in the required job, through `tools/Invoke-WithPlaywrightImage.ps1` (ADR-0061, GAP-033). It reads each project's restore graph. When one holds Microsoft.Playwright, the step runs `dotnet test` inside Microsoft's Playwright .NET image, which holds that version's Chromium and its system libraries. Without such a project it runs on the runner, as other tests do. The nightly mutation run runs Stryker the same way.
- **The pin:** `.config/playwright/Dockerfile`, one line: `FROM mcr.microsoft.com/playwright/dotnet:v<version>-noble@sha256:<digest>`. The digest makes Docker check what it pulls, so no browser is downloaded unchecked.
- **The version:** the pin's version must be the Microsoft.Playwright version in `Directory.Packages.props`, because Playwright finds only its own version's browsers. CI fails, naming both, when they differ, or when a Playwright project has no pin.
- **Apps:** a new app gets the kit's pin as a file of its own, and its `dependabot.yml` watches it. An app made earlier gets the file from the kit sync, and adds the template's docker entry to its `dependabot.yml` itself.
- **The SDK:** the image's own .NET SDK is the 10.0.1xx band, which `global.json` rules out. So the container runs the SDK `actions/setup-dotnet` installed on the runner, shared read-only.
- **Tests that start containers of their own:** every test project runs in the image, Testcontainers ones too. They reach the runner's Docker through its socket, and since the container shares the runner's network, their containers' ports are on localhost: the container gets `TESTCONTAINERS_HOST_OVERRIDE=localhost`, unless the repo sets its own. The web UI fixture's `ContainerTests` starts a container from its E2E project, so the kit's CI proves it (GAP-047). Run locally, that test needs Docker running.
- **When Playwright moves:** Dependabot opens one PR for the package and another for the image, and CI fails both until they match. Push the image PR's change to the package PR's branch, close the image PR, and leave the package PR for the owner to merge, since image bumps are the owner's (`.github/dependabot.yml`). The image PR waits no cooldown (GAP-046), so its digest was read on the image's first days: re-read it by hand (below) when you move the change, and if the image PR names a newer version than the package PR, pin the package's version by hand instead. To pin a version by hand, take the digest of the tag's image index: `docker buildx imagetools inspect mcr.microsoft.com/playwright/dotnet:v<version>-noble`, the `Digest:` line.

**On your machine.** The tests need the Chromium build the Microsoft.Playwright version pins. Installing it is the owner's step ("Always ask" in AGENTS.md): after a build, `pwsh tests/<App>.E2E.Tests/bin/Debug/net10.0/playwright.ps1 install chromium` (the target framework folder is the project's). Without it, the tests fail with Playwright's own message naming that command. On Windows, clone into a short folder, such as `C:\src\<repo>`. Playwright's build copies files nested more than 90 characters deep into each E2E project's build output. From a clone whose deepest output path was 286 characters, Microsoft's coverage collector wrote an empty report for the E2E project, without a warning, and the coverage gate then failed the web project as one no test loads; the same commit cloned into a short folder was counted, and one whose deepest path was 263 characters was counted too. To check, find the longest path under the E2E project's `bin` folder. The gate names each empty report (the collector names them by a GUID, not by project) and points here. CI runs the tests on Linux, where no report has come back empty.

## Performance and load tests

TST-009, ADR-0062. Both check a budget kept in the repo, and both run in `.github/workflows/performance.reusable.yml`: nightly and on demand in an app, and also on every pull request in the kit. Shared runners vary from run to run, so it's never a required check. A red run on a pull request is a finding to answer before merging: fix the change, or change the budget and give the reason in the pull request.

**Benchmarks.** A benchmarks project is `tests/<App>.Benchmarks`. `tests/Directory.Build.props` makes it a BenchmarkDotNet console app; it isn't a test project. Its `Program.cs` calls `BenchmarkSwitcher.FromAssembly(typeof(Program).Assembly).Run(args)`, and each benchmark class is public, unsealed and marked `[MemoryDiagnoser]`, and, being public, it and its benchmarks carry XML documentation comments (STY-008). Beside it, `benchmark-budget.json` gives each benchmark, by its full name, a `maxMeanNanoseconds` and a `maxAllocatedBytes`. Allocations don't vary, so set that budget to what the benchmark allocates. Time varies, so set it to about twice the mean the CI run measured: read it in the run's `benchmark-results` artifact (the sample's `Bookmark.Create`: 842.5 ns on the runner, so 1,700). `Test-BenchmarkBudget.ps1` fails a benchmark over budget, one without a budget or without a result, a budget with no benchmark, and a report without allocations. The kit's sample benchmarks `Bookmark.Create` (`sample/tests/Bookmarks.Benchmarks`).

**Load tests.** A load test is `tests/load/`. `locustfile.py` describes what users do; `locust.conf` sets how many users, how fast they start and how long the run lasts; `load-budget.json` sets the limits. Its `"Aggregated"` entry, the whole run, needs a `maxFailureRatio`. It and any request Locust names (`"<Type> <Name>"`, such as `"GET /bookmarks/[id]"`; give a request with an id in its URL a `name=`) can set `maxMilliseconds` for any of Locust's percentiles, such as `"95%"`. Set them to about twice what the run's `load-test-results` artifact shows, and no lower than 100 ms: one pause on a shared runner costs tens of milliseconds (the sample's 95th percentile was 4 ms, its 99th 8 ms, and the slowest request 540 ms). The workflow starts the app the caller names in `load-test-project`, built in Release, in Production, on `load-test-url`, and waits for `/health`. With `load-test-user-jwt: true` it issues a token with `dotnet user-jwts` and hands it to the locustfile as `LOAD_TEST_TOKEN`. `Test-LoadBudget.ps1` fails a percentile or failure ratio over budget, a run or budgeted request with no requests, and any exception in the locustfile. The numbers measure the app on a shared runner; a load test of a deployed app waits for a deployment pipeline (GAP-015). The kit's sample load tests the bookmarks API (`sample/tests/load`).

Locust is pinned with every package it pulls in, by hash, in the kit's `.config/locust/requirements.txt`, for Linux and the Python in `.config/locust/.python-version`, where CI runs it. To run a load test locally, install Locust your own way. An app's locustfile can't add Python packages of its own.

## Script tests

**Run them in a child process, and restore files through git** (ADR-0092). Locally, the kit's Pester tests run only through `tools/Invoke-KitTests.ps1`, which starts a `pwsh -NoProfile` process with `$ErrorActionPreference` set to `Stop` (as CI's steps are), from the repo root, with literal paths, and returns the counts; a run in which no test passed or failed exits 1. Claude Code asks before `Invoke-Pester` typed into its PowerShell tool, whose session keeps variables between calls: twice a Pester run there left a path variable pointing into Pester's own module folder, and an agent's later "restore" of a script overwrote a Pester file. An agent puts a file back with `git restore -- <path>`, never by writing saved text to a path held in a session variable; `tools/Invoke-Mutant.ps1` restores from memory only inside its own script scope, and refuses to run dot-sourced. CI calls `Invoke-Pester` directly: each run gets a fresh runner. On Windows, `Initialize-DevMachine.ps1` (in `tools/`, or `.kit/tools/` in an app) checks that Pester's signed files are still validly signed.

A Pester test file that makes git repos imports `tools/tests/TestGit.psm1`. It calls `Set-TestGitEnvironment` in its `BeforeAll` and `Restore-TestGitEnvironment` in its `AfterAll`, and makes any bare repo it pushes into with `New-TestGitRemote`. Nothing git reads from the machine reaches a test repo:
- **Inherited git variables:** every `GIT_*` variable is removed while tests run (`GIT_CONFIG`, `GIT_DIR`, `GIT_DEFAULT_HASH`, config handed down from a parent git, and the rest). Only `GIT_TRACE*` stays, since it records what git does without changing it.
- **Config, ignore and attributes files:** no global or system config (`GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM`), no system attributes (`GIT_ATTR_NOSYSTEM`), and the default per-user ignore and attributes files replaced by an empty one (`core.excludesFile`, `core.attributesFile`).
- **Templates:** `GIT_TEMPLATE_DIR` points at an empty directory of the run's own, which Restore removes. It's private to your account: 0700 off Windows, and on Windows as private as your own `%TEMP%`.

So a global hook, a team template, or a `.vscode/` line in `~/.config/git/ignore` can't change a test. Every repo commits as the fixture and unsigned, through git's `GIT_AUTHOR_*` and `GIT_COMMITTER_*` variables and its `GIT_CONFIG_COUNT` settings, which outrank a repo's own config too. git also starts no background maintenance and no file-system monitor. One consequence: a `safe.directory` entry in your global or system config doesn't apply either, so run the tests from a checkout your own account owns. The tests list the checkout's own files before switching this on, so your global ignore rules still apply to them; only `Test-RepoGitIgnore`, below, reads the checkout with the test settings on. A repack started by a fixture commit once raced a test's next lookups and failed 11 tests, but only for some file contents. `TestGit.Tests.ps1` fails when a file that makes repos doesn't use the helper, or makes a bare remote by hand. A test that runs a script or a hook against a repo runs it in a repo it made, passing that repo's path or starting the process there, never in the directory the tests run from. Only the tests that check the kit's own files read the checkout, and only for its files. The commit-msg hook skips a merge in progress in the repo it runs in, so once, run from a kit checkout mid-merge, the hook let a bad subject through and its rejection tests failed. No check enforces that rule. A test that checks a file stays out of commits uses `Test-RepoGitIgnore`, which judges the root `.gitignore` on its own: a line in your clone's `.git/info/exclude` would otherwise hide one missing from it. It stops if the repo commits a `.gitignore` below the root (one not yet added to git isn't seen), which could un-ignore the file. `TestGit.Tests.ps1` fails when a test file runs `git check-ignore` itself; other ways of reading ignore rules, such as `git status --ignored`, aren't checked.
