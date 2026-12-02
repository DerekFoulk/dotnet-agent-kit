---
topic: testing
proposals:
  - id: TST-002
    statement: "Every plan includes a test list; turn one item at a time into a failing test, never the whole list up front."
    why: "Canon TDD: converting the whole list first locks in early design choices that later tests show were wrong. An agent took the test list from Kent Beck's Canon TDD, a practitioner's page, and made it a step of every plan (brief D18, ADR-0018); the owner approved the brief, which isn't adopting a rule, and no words of his name a test list, so under his policy (2026-11-29, ADR-0090 decision 17) it's a proposal until he adopts or drops it. His own practice is TST-001."
    strength: must
    sources: ["ADR-0018"]
    origin:
      - part: "Every plan includes a test list"
        by: agent
        proposed: "2026-11-01, the kit brief (D18, commit 091c16e0)"
      - part: "Turn one item of the test list at a time into a failing test, never the whole list up front (Kent Beck's Canon TDD)"
        by: agent
        proposed: "2026-11-01, the kit brief (D18, commit 091c16e0)"
  - id: TST-006
    statement: "Every kit script and check has Pester tests, written first."
    why: "Scripts are code. An agent applied the owner's test-first rule (TST-001) to the kit's own scripts and checks (ADR-0011); the owner approved the brief, which isn't adopting a rule, and no words of his name Pester or tests for the kit's scripts, so under his policy (2026-11-29, ADR-0090 decision 17) it's a proposal until he adopts or drops it."
    strength: must
    sources: ["ADR-0011"]
    origin:
      - part: "Every kit script and check has Pester tests, written first"
        by: agent
        proposed: "2026-11-01, the kit brief (ADR-0011, commit 091c16e0)"
  - id: TST-011
    statement: "Write test names without underscores (AddRejectsAMissingRequestByName); keep try out of a test; and put shared setup in a helper method, not a constructor every test runs, even when every test needs the same initialization (this departs from TST-010's \"for synchronous initialization, prefer the constructor\")."
    why: "Agents' additions to Microsoft's unit-testing best practices, so a test reads the same in every repo. The owner accepted them only in batch answers (2026-11-09, 2026-11-13), which aren't adopting a rule, so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them. Microsoft's own examples use Method_Scenario_ExpectedBehavior, and its page prefers the constructor for synchronous initialization. The rest of the old rule is Microsoft's: the three-part names and a seam for static references such as the clock are TST-010's, and arrange, act and assert is TST-013's."
    strength: should
    origin:
      - part: "Test names written without underscores"
        by: agent
        proposed: "2026-11-09, kit session 90a76337, the rules ratification table"
      - part: "Keep try out of a test"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the rules audit"
      - part: "Shared setup is a helper method, not a constructor every test runs"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the rules audit"
  - id: TST-014
    statement: "Commit the failing test (red) and the change that makes it pass (green) separately, the red failing on an assertion and the green passing the full suite; then refactor on green."
    why: "Canon TDD and Martin Fowler's refactoring step, practitioners' advice an agent brought in (brief D18, ADR-0018): a test seen failing on an assertion proves it tests something, and the full suite at green proves nothing else broke. The owner's own words, which TST-001 keeps, are that his tests fail at first and he then writes the code until they pass; the separate commits, the full suite and the refactor step were approved only with the brief, so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them. GIT-005 holds the commit markers."
    strength: must
    sources: ["ADR-0018"]
    origin:
      - part: "Commit the red and the green separately, the red failing on an assertion"
        by: agent
        proposed: "2026-11-01, the kit brief (D18, commit 091c16e0)"
      - part: "The full suite passes at green"
        by: agent
        proposed: "2026-11-01, the kit brief (D18, commit 091c16e0)"
      - part: "Then refactor on green"
        by: agent
        proposed: "2026-11-01, the kit brief (D18, commit 091c16e0)"
  - id: TST-015
    statement: "Each part of an app gets the test kinds in the brief's test matrix, architecture, contract and mutation tests among them, in one test project per production project plus the shared IntegrationTests, FunctionalTests, E2E.Tests and Architecture.Tests projects."
    why: "An agent wrote the matrix of which kinds each part gets and the project layout (brief section 6.7). The owner wants every kind of test to the extent that's best practice (TST-003), but he didn't answer the test-matrix card, approved the matrix and the layout only with the brief, and answered architecture and mutation tests with interest in trying them, so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them. Test-TestMatrix.ps1 checks this layout as TST-003's enforcement."
    strength: must
    sources: ["ADR-0058", "ADR-0099"]
    origin:
      - part: "Architecture and mutation tests among the kinds"
        by: agent
        proposed: "2026-10-26, claude.ai 'Automated stock trading software plan'"
      - part: "Contract tests among the kinds"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.7, commit 091c16e0)"
      - part: "Which kinds each part gets (the brief's test matrix)"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.7, commit 091c16e0)"
      - part: "One test project per production project plus the shared IntegrationTests, FunctionalTests, E2E.Tests and Architecture.Tests projects"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.7, commit 091c16e0)"
  - id: TST-016
    statement: "Mutation score of at least 85%, checked nightly."
    why: "The mutation score checks that the tests catch wrong code, not just run it (ADR-0039). The owner's question on 2026-11-04 named it only as later, beside the coverage gate he ratified (TST-004), so under his policy (2026-11-29, ADR-0090 decision 17) it's a proposal until he adopts or drops it; mutation.reusable.yml still runs Stryker.NET nightly and goes red below 85%, which isn't a required check."
    strength: should
    sources: ["ADR-0039"]
    origin:
      - part: "Mutation score 85%, nightly"
        by: agent
        proposed: "2026-11-01, the kit brief (commit 091c16e0)"
  - id: TST-017
    statement: "Use the kit's test toolset: in the kit, the tools templates/app-intake.json lists for each test type (TST-007 keeps that list); in an app, the ones its docs/app-profile.md chose from it. A different tool needs an ADR."
    why: "One toolset, listed in one place. Agents picked most of its tools (brief D3, ADR-0003), and the list's home, an app's profile and the ADR for a different tool are agents' design; the owner approved them only with the brief or in batch answers, so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them. His own choices, Playwright over Selenium, Locust for load tests and the one toolset card, are TST-005's."
    strength: must
    sources: ["ADR-0003", "ADR-0058"]
    origin:
      - part: "The kit's other tools (xUnit, Moq, FluentAssertions, Bogus, bUnit, Testcontainers, ArchUnitNET, FsCheck, Stryker, WireMock.Net, Respawn, axe, BenchmarkDotNet and the rest)"
        by: agent
        proposed: "2026-11-01, the kit brief (D3, ADR-0003)"
      - part: "In the kit, the tools templates/app-intake.json lists (TST-007 keeps that list)"
        by: agent
        proposed: "2026-11-12, kit session 90a76337, the rules audit (D2)"
      - part: "In an app, the tools its docs/app-profile.md chose from the kit's list"
        by: agent
        proposed: "2026-11-11, kit session 90a76337 (ADR-0058)"
      - part: "A different tool needs an ADR"
        by: agent
        proposed: "2026-11-01, the kit brief (commit 091c16e0)"
---

# Testing proposals

Agents' proposals for `docs/standards/testing.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
