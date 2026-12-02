---
topic: craft
proposals:
  - id: CRF-006
    statement: "Business rules always know nothing of UI, persistence or transport, held at must where CRF-017 recommends keeping concerns apart; once input is validated where it enters the system, as CRF-018 recommends, the code inside trusts it; and SEC-010 says how an API validates a request."
    why: "It proposes the kit's tightening of separation of concerns, and what follows from validating at the boundary. Keeping concerns apart is CRF-017's (Microsoft), and validating data where it crosses a trust boundary CRF-018's (OWASP), both shoulds. It was a rule until 2026-11-29, when the owner's policy (ADR-0090 decision 17) found no words of his adopting these parts: he said the principles on a page he pointed to should be enforced (2026-11-08), which isn't his words for this wording, and the 2026-11-13 rules audit got only a blanket yes. Its architecture tests now rest on CRF-017 and, for LayerTests, ARC-016 (both shoulds; ARC-001 and ARC-003 are proposals too), and its test matrix part on TST-003."
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17", "https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html, retrieved 2026-11-17"]
    origin:
      - part: "Business rules always know nothing of UI, persistence or transport, at must"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "Validated input is what the code inside trusts"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "SEC-010 says how an API validates a request"
        by: agent
        proposed: "2026-11-13, kit session 90a76337 (the rules audit)"
  - id: CRF-007
    statement: "Namespaces depend on each other without cycles; dependencies point toward the more stable, more abstract code; and each project holds classes that change together and are reused together (high cohesion, low coupling)."
    why: "It proposes Robert C. Martin's acyclic dependencies, stable dependencies and abstractions, and component cohesion principles, applied to namespaces and projects; no authority's page directs them. The owner said \"Use these too\" of an article he pointed to (2026-11-08), before the agent summarized it, which isn't his words for these, so it was a rule until 2026-11-29 (ADR-0090 decision 17). NamespaceCycleTests still fails on a cycle until it's changed to warn; TST-003 holds the test matrix part."
    strength: must
    sources: ["ADR-0043", "https://web.archive.org/web/20220121055640/http://butunclebob.com/ArticleS.UncleBob.PrinciplesOfOod, retrieved 2026-11-17", "https://en.wikipedia.org/wiki/Acyclic_dependencies_principle, retrieved 2026-11-17"]
    origin:
      - part: "Namespaces depend on each other without cycles (acyclic dependencies)"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's summary of the article he pointed to)"
      - part: "Dependencies point toward the more stable, more abstract code (stable dependencies and abstractions)"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's summary of the article he pointed to)"
      - part: "Each project holds classes that change together and are reused together (high cohesion, low coupling)"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's summary of the article he pointed to)"
  - id: CRF-008
    statement: "Stay within the metric limits: cyclomatic complexity 15 per method, class coupling 40 types per member and 95 per type, inheritance 5 levels deep, and a maintainability index of at least 10; raising a limit, or suppressing a metric rule for a whole project, needs an ADR."
    why: "It proposes the limits ADR-0043 chose: 15 for complexity, which the agent reported the article the owner pointed to suggests, and Microsoft's analyzer defaults for the others, which Microsoft's pages state as defaults, not recommendations. Microsoft's complexity page quotes NIST: limits over 10 should be reserved for projects with several operational advantages, and limits as high as 15 have been used successfully, which allows 15 but doesn't direct it. The owner never named a number, so it was a rule until 2026-11-29 (ADR-0090 decision 17). The build still fails on a breach: no rule lists CA1501, CA1502, CA1505, CA1506 or CA1509, so TreatWarningsAsErrors keeps them errors, and tools/tests/BuildConfig.Tests.ps1 checks this statement's numbers against CodeMetricsConfig.txt."
    strength: must
    sources: ["ADR-0043", "https://learn.microsoft.com/visualstudio/code-quality/code-metrics-cyclomatic-complexity, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca1506, retrieved 2026-11-17"]
    origin:
      - part: "Cyclomatic complexity 15 per method"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's summary of the article he pointed to)"
      - part: "Class coupling 40 per member and 95 per type, inheritance 5 levels, maintainability index at least 10: Microsoft's analyzer defaults"
        by: agent
        proposed: "2026-11-10, ADR-0043 (PR 36)"
      - part: "Raising a limit, or suppressing a metric rule for a whole project, needs an ADR"
        by: agent
        proposed: "2026-11-10, PR 36 review 1 (commit c36cd003)"
  - id: CRF-009
    statement: "Avoid tight coupling, untestable code, premature optimization and names that don't say what a thing is (four of William Durand's STUPID anti-patterns), and design each part to be tested in isolation and each module separable enough to be deployed on its own later (ARC-001: one deployable app, with modules that can become services)."
    why: "It proposes the STUPID anti-patterns that no authority covers, which an agent added because the address of the article the owner pointed to names them, and the article's design for testability and deployability. Avoiding Singletons and other mutable global state is CRF-020's (Microsoft's dependency injection guidelines), and avoiding duplication CRF-015's and the owner's CRF-003's. The owner's \"Use these too\" (2026-11-08) names an article, not these words, so it was a rule until 2026-11-29 (ADR-0090 decision 17)."
    strength: must
    sources: ["ADR-0008", "https://williamdurand.fr/2013/07/30/from-stupid-to-solid-code/, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines, retrieved 2026-11-17"]
    origin:
      - part: "Avoid tight coupling"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "Avoid untestable code"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "Avoid premature optimization"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "Avoid names that don't say what a thing is"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "Design each part to be tested in isolation"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's summary of the article he pointed to)"
      - part: "Each module separable enough to be deployed on its own later (ARC-001)"
        by: agent
        proposed: "2026-11-10, PR 36 review 2 (commit ef80f15f)"
  - id: CRF-013
    statement: "Wherever the tests run the app, they turn on registration validation (ValidateOnBuild) as well as the scope validation CRF-020 asks for, in every environment they use, not only in Development, so a misregistration fails a test; the app's own setting is left as it is."
    why: "It proposes the kit's design of the dependency injection check. Scope validation is CRF-020's, which quotes Microsoft's guidelines (enable scope validation, a must), and its gates now sit there. Microsoft's pages describe ValidateOnBuild's defaults without directing it, and validating in every environment the tests use is an agent's design. The 2026-11-13 rules audit got only a blanket yes, and PR 81 was merged in auto mode, so it was a rule until 2026-11-29 (ADR-0090 decision 17)."
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines, retrieved 2026-11-17", "https://learn.microsoft.com/aspnet/core/fundamentals/minimal-apis?view=aspnetcore-10.0#validatescopes-and-validateonbuild, retrieved 2026-11-17"]
    origin:
      - part: "Registration validation (ValidateOnBuild) too"
        by: agent
        proposed: "2026-11-13, kit session 90a76337 (the rules audit)"
      - part: "Wherever the tests run the app, in every environment they use, not only in Development; the app's own setting is left as it is"
        by: agent
        proposed: "2026-11-15, PR 81 (commit 4e3d82a0)"
  - id: CRF-021
    statement: "The members that change a type's state keep it valid; and the domain is persistence-ignorant, its code unaffected by the choice of persistence technology: a domain assembly references no persistence library (EF Core, ADO.NET), and its types carry no persistence attributes and no constructor only the database needs."
    why: "It proposes keeping state valid and making persistence ignorance a requirement. Encapsulation itself is CRF-014's (Microsoft, a should). Microsoft's architectural principles only describe persistence ignorance, as valuable, and list a required parameterless constructor and persistence-specific required attributes among its violations, with no directive word. The 2026-11-13 rules audit got only a blanket yes, and PR 81 was merged in auto mode, so it was a rule until 2026-11-29 (ADR-0090 decision 17). SharedLibraryTests still fails on a domain assembly that references EF Core or ADO.NET until it's changed to warn; TST-003 holds the test matrix part."
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    origin:
      - part: "The members that change a type's state keep it valid"
        by: agent
        proposed: "2026-11-15, PR 81 (commit 4e3d82a0)"
      - part: "The domain is persistence-ignorant, its code unaffected by the choice of persistence technology"
        by: agent
        proposed: "2026-11-13, kit session 90a76337 (the rules audit)"
      - part: "A domain assembly references no persistence library (EF Core, ADO.NET)"
        by: agent
        proposed: "2026-11-15, PR 81 (commit 4e3d82a0)"
      - part: "Its types carry no persistence attributes and no constructor only the database needs"
        by: agent
        proposed: "2026-11-15, the review of the dependency injection and craft rules (commit 0c7a53e5)"
  - id: CRF-022
    statement: "A safety net that stays (a retry, a guard for a case that shouldn't happen, a suppressed warning) is labelled as one where it lives, with the reason it's needed."
    why: "Split from CRF-001 on 2026-11-29 (ADR-0090 decision 17): the owner's words forbid any workaround, and this clause, an agent's, allows a labelled net; it had only the blanket yes of the 2026-11-13 rules audit. Kit.CodeShape's '// CRF-001 safety net:' label on each '!' is STY-005's requirement, and names this clause."
    strength: must
    origin:
      - part: "A safety net that stays is labelled as one where it lives, with the reason it's needed"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's reply about the Stryker report check)"
  - id: CRF-023
    statement: "A design known to be worse is never shipped as good enough without saying so: the PR names the better design and why it waits, and plans it (a scorecard gap, or a follow-up PR or session)."
    why: "Split from CRF-002 on 2026-11-29 (ADR-0090 decision 17): the owner's words say never settle, and this exception, an agent's, lets a design wait if it's disclosed and planned; it had only the blanket yes of the 2026-11-13 rules audit. The PR template's 'For the owner' and 'Not verified' sections carry it."
    strength: must
    origin:
      - part: "Without saying so: name the better design and why it waits, and plan it in the same PR (a scorecard gap, or a follow-up PR or session)"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170, and its review 1, commit c36cd003)"
  - id: CRF-024
    statement: "Every piece of knowledge has one authoritative source (DRY is about knowledge, not text): any other place that states a rule, value or behavior is generated from that source, checked against it or points to it."
    why: "Split from CRF-003 on 2026-11-29 (ADR-0090 decision 17): the owner named DRY, and this reading of it, from The Pragmatic Programmer, and its generated-checked-or-points-to design are an agent's; Microsoft's narrower guidance on behavior is CRF-015. Many of the kit's scripts and tests cite CRF-003 for this design."
    strength: must
    sources: ["https://pragprog.com/tips/, retrieved 2026-11-17"]
    origin:
      - part: "Every piece of knowledge has one authoritative source; DRY is about knowledge, not text"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "Any other place that states a rule, value or behavior is generated from that source, checked against it or points to it"
        by: agent
        proposed: "2026-11-10, PR 36 review 1 (commit c36cd003)"
  - id: CRF-025
    statement: "Build the simplest design that is fully correct for today's requirements, never a simpler design that's less correct, with no big design up front; how much structure an app gets is ARC-009's to settle."
    why: "Split from CRF-004 on 2026-11-29 (ADR-0090 decision 17): the owner named KISS and YAGNI, and these readings are an agent's. No big design up front is from a page he pointed to and from Fowler, not his words."
    strength: must
    sources: ["ADR-0018", "https://martinfowler.com/articles/designDead.html, retrieved 2026-11-10"]
    origin:
      - part: "No big design up front"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "The simplest design that is fully correct for today's requirements, never a simpler design that's less correct"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's reply on the fundamentals)"
      - part: "How much structure an app gets is ARC-009's to settle"
        by: agent
        proposed: "2026-11-11, ARC-009 and ADR-0049 (commit 884723ac)"
  - id: CRF-026
    statement: "SOLID as the kit defines it: a class is extended without being edited (open-closed), usable wherever its base type is (Liskov substitution), and has small interfaces shaped by its clients (interface segregation); every dependency is passed in as a constructor or method parameter, never from business code to infrastructure details; and single responsibility, dependency inversion and explicit dependencies, which CRF-016 recommends, are held at must."
    why: "Split from CRF-005 on 2026-11-29 (ADR-0090 decision 17): the owner named SOLID, and these definitions, from Martin and the SOLID references, are an agent's; Microsoft's guidance on three of the principles is CRF-016, a should."
    strength: must
    sources: ["https://web.archive.org/web/20220121055640/http://butunclebob.com/ArticleS.UncleBob.PrinciplesOfOod, retrieved 2026-11-17", "https://en.wikipedia.org/wiki/SOLID, retrieved 2026-11-17", "https://en.wikipedia.org/wiki/Liskov_substitution_principle, retrieved 2026-11-17"]
    origin:
      - part: "The open-closed, Liskov substitution and interface segregation definitions"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170)"
      - part: "Every dependency passed in as a constructor or method parameter, never from business code to infrastructure details"
        by: agent
        proposed: "2026-11-10, PR 36 review 1 (commit c36cd003)"
      - part: "CRF-016's single responsibility, dependency inversion and explicit dependencies held at must"
        by: agent
        proposed: "2026-11-17, the split of Microsoft's principles into quoted rules (commit 5f14fe70)"
  - id: CRF-027
    statement: "Lifting a ban in BannedSymbols.txt, even for one member, needs an ADR."
    why: "Split from CRF-010 on 2026-11-29 (ADR-0090 decision 17): the owner adopted the rule and its banned-API gate, and this clause, an agent's, had only the blanket yes of the 2026-11-13 rules audit."
    strength: must
    sources: ["ADR-0043"]
    origin:
      - part: "Lifting a ban in BannedSymbols.txt, even for one member, needs an ADR"
        by: agent
        proposed: "2026-11-10, PR 36 review 1 (commit c36cd003)"
  - id: CRF-028
    statement: "Consider a unit over the rule of ten (CRF-012) a reason to look for a split, not a defect, which code review reports as a Consider."
    why: "Split from CRF-012 on 2026-11-29 (ADR-0090 decision 17): an agent's framing from the 2026-11-13 rules audit, which got only a blanket yes. The owner's own \"I tend to aim for\" already carries the meaning."
    strength: consider
    origin:
      - part: "More is a reason to look for a split, not a defect (an advisory Consider in code review)"
        by: agent
        proposed: "2026-11-13, kit session 90a76337 (the rules audit)"
---

# Craft proposals

Agents' proposals for `docs/standards/craft.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
