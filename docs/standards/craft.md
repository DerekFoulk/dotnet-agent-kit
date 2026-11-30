---
topic: craft
rules:
  - id: CRF-001
    statement: "Fix the root cause of every defect, never work around it; a safety net that stays (a retry, a guard for a case that shouldn't happen, a suppressed warning) is labelled as one where it lives, with the reason it's needed."
    why: "The owner: never \"a janky fix, a 'work-around' or otherwise 'settle' for a suboptimal change\"; a workaround hides the defect it leaves behind."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Fix the root cause of every defect, never work around it"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.) AND do not ever introduce a janky fix, a \"work-around\" or otherwise \"settle\" for a suboptimal change. I want us to aim for perfection in everything we do."
        said: "2026-11-08, kit session 90a76337"
      - part: "A safety net that stays is labelled as one where it lives, with the reason it's needed"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-001)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "no tool can tell a fix from a workaround; the plan-checklist skill asks for the root cause, and code review checks it"
    scope: core
    paths: ["**"]
  - id: CRF-002
    statement: "Never ship a design known to be worse as good enough without saying so: name the better design and why it waits, and plan it in the same PR (a scorecard gap, or a follow-up PR or session)."
    why: "Settling quietly is how a known defect becomes permanent; saying so and planning it keeps the aim at the best design."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Never settle for a suboptimal change"
        by: owner
        words: "do not ever introduce a janky fix, a \"work-around\" or otherwise \"settle\" for a suboptimal change. I want us to aim for perfection in everything we do."
        said: "2026-11-08, kit session 90a76337"
      - part: "A design known to be worse is named as such, with the better design and why it waits, and planned in the same PR (a scorecard gap, or a follow-up PR or session)"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-002)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "only a person or code review can know a better design exists; the PR template's 'For the owner' and 'Not verified' sections carry it"
    scope: core
    paths: ["**"]
  - id: CRF-003
    statement: "Every piece of knowledge has one authoritative source (DRY is about knowledge, not text): any other place that states a rule, value or behavior is generated from that source, checked against it or points to it, while code that only looks alike but changes for different reasons stays apart, as CRF-015 recommends."
    why: "CRF-015 holds what Microsoft's page says, as a should (avoid specifying behavior in multiple places; keep coincidental repetition apart); the kit holds keeping apart what only looks alike at must, checks duplication with a tool, and extends the idea to every rule, value and behavior. A fact stated twice is eventually updated once, and the system disagrees with itself; binding together what only looks alike couples it to the wrong abstraction."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "DRY, one of the fundamentals the kit enforces"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.)"
        said: "2026-11-08, kit session 90a76337"
      - part: "Every piece of knowledge has one authoritative source; DRY is about knowledge, not text (from The Pragmatic Programmer)"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-003)"
        words: "Yes, accept them"
      - part: "Any other place that states a rule, value or behavior is generated from that source, checked against it or points to it"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-003)"
        words: "Yes, accept them"
      - part: "Code that only looks alike but changes for different reasons stays apart, held at must where CRF-015 recommends it"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-003)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "https://pragprog.com/tips/, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Test-Duplication.ps1 runs PMD CPD in dotnet-ci.reusable.yml and fails when 100 tokens or more repeat in hand-written C#, outside a CPD-OFF region (ADR-0051)"
      - kind: advisory
        in: [kit, app]
        how: "checked by code review: each CPD-OFF region's reason, whether a repeat is knowledge or code that only looks alike, and duplication outside C# (docs, config, scripts) or in a file CPD can't read, or a copy with renamed variables or changed literals"
    scope: core
    paths: ["**"]
  - id: CRF-004
    statement: "Build the simplest design that is fully correct for today's requirements (KISS, YAGNI): no speculative layer, option or abstraction and no big design up front, and never a simpler design that's less correct; how much structure an app gets is ARC-009's to settle."
    why: "Speculative design costs now and is usually wrong later; design that grows test by test fits the requirements it meets. Simple never means cutting a corner."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "KISS, one of the fundamentals the kit enforces"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.)"
        said: "2026-11-08, kit session 90a76337"
      - part: "YAGNI and no big design up front, from the page he pointed to for his 'etc.'"
        by: owner
        words: "Assuming the author is not wrong on any of them, I think the other principals (acronyms, whatever) should also be remembered/enforced..."
        said: "2026-11-08, kit session 90a76337"
      - part: "The simplest design that's fully correct for today's requirements, never a simpler one that's less correct; no speculative layer, option or abstraction; how much structure an app gets is ARC-009's"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-004)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "ADR-0018", "https://martinfowler.com/bliki/Yagni.html, retrieved 2026-11-10", "https://martinfowler.com/articles/designDead.html, retrieved 2026-11-10"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "no tool can judge what a requirement needs; the plan-checklist skill asks, and code review checks"
    scope: core
    paths: ["**"]
  - id: CRF-005
    statement: "Classes follow SOLID: one reason to change (single responsibility), extended without being edited (open-closed), usable wherever their base type is (Liskov substitution), small interfaces shaped by their clients (interface segregation), and every dependency explicit, passed in as a constructor or method parameter, and pointing toward abstractions, never from business code to infrastructure details (dependency inversion, explicit dependencies); CRF-016 recommends single responsibility, dependency inversion and explicit dependencies, and this rule holds them at must."
    why: "CRF-016 holds the three that Microsoft's page states, as shoulds (single responsibility, dependency inversion, explicit dependencies); open-closed, Liskov substitution and interface segregation come from Martin and the SOLID references. Each principle keeps a change local: a class with one job, honest dependencies and substitutable subtypes can change or be replaced without breaking its callers."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Classes follow SOLID, single responsibility and dependency inversion among its five, held at must where CRF-016 recommends them"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.)"
        said: "2026-11-08, kit session 90a76337"
      - part: "Open-closed, Liskov substitution and interface segregation, as Martin and the SOLID references define them"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-005)"
        words: "Yes, accept them"
      - part: "Every dependency explicit, passed in as a constructor or method parameter, and pointing toward abstractions, never from business code to infrastructure details (explicit dependencies, held at must where CRF-016 recommends it)"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-005)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17", "https://web.archive.org/web/20220121055640/http://butunclebob.com/ArticleS.UncleBob.PrinciplesOfOod, retrieved 2026-11-17", "https://en.wikipedia.org/wiki/SOLID, retrieved 2026-11-17", "https://en.wikipedia.org/wiki/Liskov_substitution_principle, retrieved 2026-11-17"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "CA1506 and CA1501 (CRF-008) fail the build on a class with too many collaborators or too deep a hierarchy, which often signals a broken principle, but only code review can judge the principles themselves"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-006
    statement: "Keep concerns apart, as CRF-017 recommends (software separated by the kinds of work it performs, business rules ideally in a project of their own): business rules always know nothing of UI, persistence or transport; and beyond CRF-018's validation where data crosses a trust boundary, input is validated where it enters the system (a request, a message, a file, configuration), so the code inside can trust it; SEC-010 says how an API validates a request."
    why: "Business logic that doesn't depend on details is easy to test and change; validating at the boundary stops bad input before it spreads (garbage in, garbage out). CRF-017 and CRF-018 hold what Microsoft and OWASP say, as shoulds; the kit holds the separation at must, adds that it always holds, and adds that input is validated where it enters, so the code inside can trust it."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Separation of concerns and garbage in, garbage out, from the page he pointed to for his 'etc.', are enforced (concerns kept apart at must, where CRF-017 recommends it)"
        by: owner
        words: "Assuming the author is not wrong on any of them, I think the other principals (acronyms, whatever) should also be remembered/enforced..."
        said: "2026-11-08, kit session 90a76337"
      - part: "Business rules always know nothing of UI, persistence or transport"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-006)"
        words: "Yes, accept them"
      - part: "Input is validated where it enters the system (a request, a message, a file, configuration), so the code inside can trust it; SEC-010 says how an API validates a request"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which proposed OWASP's source and the SEC-010 pointer)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17", "https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared architecture tests (tools/AppTests/Architecture), which tests/Directory.Build.props compiles into every *.Architecture.Tests project, the sample's and an app's, which names its assemblies by layer in its own part of AppLayers (ADR-0081): LayerTests and SharedLibraryTests fail when business code depends on infrastructure, UI or the API (ARC-001, ARC-003); an app with a layered project and no such project fails TST-003's test matrix check (tools/Test-TestMatrix.ps1, ADR-0099)"
      - kind: advisory
        in: [kit, app]
        how: "validation at the boundary, checked by code review; for an API request, SEC-010's tests; those tests name CRF-006 in their Rule traits, so a failure fails though SEC-010 is a should (ADR-0090 decision 13)"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-007
    statement: "Namespaces depend on each other without cycles; dependencies point toward the more stable, more abstract code; and each project holds classes that change together and are reused together (high cohesion, low coupling)."
    why: "A cycle makes every namespace in it change and test as one; depending on stable abstractions keeps volatile details from rippling inward."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "The coupling and cohesion principles of the article he pointed to: acyclic dependencies, stable dependencies and abstractions, component cohesion"
        by: owner
        words: "This page says similar things. It may put more complete ideas on the table than my short list of acronyms does: https://medium.com/@programmingwithpr/best-practices-for-software-development-understanding-solid-dry-kiss-and-stupid-5b78e3df4fba\n\nUse these too"
        said: "2026-11-08, kit session 90a76337"
      - part: "The wording: namespaces without cycles, dependencies toward the more stable, more abstract code, and projects of classes that change and are reused together"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-007)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "ADR-0043", "https://web.archive.org/web/20220121055640/http://butunclebob.com/ArticleS.UncleBob.PrinciplesOfOod, retrieved 2026-11-17", "https://en.wikipedia.org/wiki/Acyclic_dependencies_principle, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared architecture tests (tools/AppTests/Architecture), which tests/Directory.Build.props compiles into every *.Architecture.Tests project, the sample's and an app's, which names its assemblies by layer in its own part of AppLayers (ADR-0081): NamespaceCycleTests (ArchUnitNET slices) fails on a cycle among each root namespace the app's assemblies share (Bookmarks in the sample) and the namespaces under it; an app with a layered project and no such project fails TST-003's test matrix check (tools/Test-TestMatrix.ps1, ADR-0099)"
      - kind: advisory
        in: [kit, app]
        how: "stable dependencies and component cohesion, checked by code review"
    scope: core
    paths: ["**/*.cs", "**/*.csproj"]
  - id: CRF-008
    statement: "Stay within the metric limits: cyclomatic complexity 15 per method, class coupling 40 types per member and 95 per type, inheritance 5 levels deep, and a maintainability index of at least 10; raising a limit, or suppressing a metric rule for a whole project, needs an ADR."
    why: "Complex, tightly coupled or deeply inherited code is where defects collect; a few limits a tool enforces beat many that people ignore. An agent chose the limits (ADR-0043): 15 for complexity, from the article the owner said to use, and Microsoft's analyzer defaults for the others; the owner approved them in the 2026-11-13 rules audit. Microsoft's pages set no limits (CA1506 and CA1502 only give defaults). Microsoft's complexity page quotes NIST, which says limits over 10 should be reserved for projects with several operational advantages, such as structured programming, code walkthroughs and a comprehensive test plan, and that limits as high as 15 have been used successfully; the kit's test-first rules and gates provide those. Nesting, statement, file-size, member-count and public-type limits are CRF-011's."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Cyclomatic complexity 15 per method, the limit an agent reported the article the owner pointed to suggests"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-008 and why 15)"
        words: "Yes, accept them"
      - part: "Class coupling 40 per member and 95 per type, inheritance 5 levels and a maintainability index of at least 10: Microsoft's analyzer defaults"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-008)"
        words: "Yes, accept them"
      - part: "Raising a limit, or suppressing a metric rule for a whole project, needs an ADR"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-008)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "ADR-0043", "https://learn.microsoft.com/visualstudio/code-quality/code-metrics-cyclomatic-complexity, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca1506, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: .globalconfig turns on CA1501, CA1502, CA1505, CA1506 and CA1509 at warning, and CodeMetricsConfig.txt sets the limits, so a breach or a malformed limit fails the build (tools/tests/BuildConfig.Tests.ps1, which also checks this statement's numbers against the file)"
    scope: core
    paths: ["**/*.cs", ".globalconfig", "CodeMetricsConfig.txt"]
  - id: CRF-009
    statement: "Avoid the STUPID anti-patterns (Singletons and other mutable global state, tight coupling, untestable code, premature optimization, names that don't say what a thing is, duplication), and design each part to be tested in isolation and each module separable enough to be deployed on its own later (ARC-001: one deployable app, with modules that can become services); CRF-020 holds Microsoft's narrower advice against stateful, static classes and members."
    why: "Each of these makes code hard to change or to test; designing for testability and deployability keeps it honest."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Design for testing in isolation and for deployability, from the article he pointed to"
        by: owner
        words: "This page says similar things. It may put more complete ideas on the table than my short list of acronyms does: https://medium.com/@programmingwithpr/best-practices-for-software-development-understanding-solid-dry-kiss-and-stupid-5b78e3df4fba\n\nUse these too"
        said: "2026-11-08, kit session 90a76337"
      - part: "Avoid the STUPID anti-patterns, from William Durand (2013): an agent added them because the article's address names them, though the article doesn't cover them"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-009)"
        words: "Yes, accept them"
      - part: "Each module separable enough to be deployed on its own later (ARC-001)"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-009)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "ADR-0008", "https://williamdurand.fr/2013/07/30/from-stupid-to-solid-code/, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines, retrieved 2026-11-17"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the coverage and mutation gates (TST-004) expose untestable code, CA1506 tight coupling, and the naming rules (CA17xx) some names, but no tool judges the design as a whole; code review checks"
    scope: core
    paths: ["**"]
  - id: CRF-010
    statement: "Use every library, tool and service as its authors document for the version in use, through its public API and documented extension points; never reach into any library's non-public members (CRF-019 holds Microsoft's guidance for .NET's own) or rely on undocumented behavior; lifting a ban in BannedSymbols.txt, even for one member, needs an ADR."
    why: "Internals and undocumented behavior change without notice in any release; the documented surface is what the authors promise to keep working. CRF-019 holds what Microsoft's unsafe-code guidance says (relying on .NET's internals isn't supported; non-public BCL members change even in servicing releases). That guidance covers BCL types and still prefers UnsafeAccessor for serialization code. Holding every library, tool and service to its authors' intent is the owner's ask (2026-11-08); the ways to enforce it, banning non-public access, UnsafeAccessor and the reflection routes in, and an ADR to lift a ban, are an agent's proposals, which the owner approved on 2026-11-08 (\"Yes, add whatever we need to to the craft PR.\") and in the 2026-11-13 rules audit; ADR-0043 records the design."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Use every library, tool and service as its authors intend"
        by: owner
        words: "What do you think about enforcing (how ever we can) a rule that we use all 3rd party libraries, tools, etc. how the author intends us to?"
        said: "2026-11-08, kit session 90a76337"
      - part: "As its authors document for the version in use, through its public API and documented extension points; never reach into non-public members or rely on undocumented behavior, with Microsoft's banned-API analyzer as the gate"
        by: agent
        approved: "2026-11-08, kit session 90a76337 (his answer to the agent's proposal)"
        words: "Yes, add whatever we need to to the craft PR."
      - part: "Lifting a ban in BannedSymbols.txt, even for one member, needs an ADR"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which listed CRF-010)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-08", "ADR-0043", "https://learn.microsoft.com/dotnet/standard/unsafe-code/best-practices, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: Microsoft.CodeAnalysis.BannedApiAnalyzers rejects the APIs in BannedSymbols.txt (BindingFlags.NonPublic, UnsafeAccessor, and the routes found so far that reach non-public members without it) with RS0030 in every project (tools/tests/BuildConfig.Tests.ps1)"
      - kind: advisory
        in: [kit, app]
        how: "relying on undocumented behavior, checked by code review"
    scope: core
    paths: ["**"]
  - id: CRF-011
    statement: "Keep nesting to 3 levels deep at most, 30 statements per member, 400 lines per file, 20 members per type, one public type per file, and classes whose methods all share state (LCOM4 of 1); a member, type or file that needs more carries the comment // CRF-011 exception: <reason>, where it lives."
    why: "Deep nesting, long members and files, types with many members, files that hold several public types, and classes whose members don't work together are where code gets hard to read and change (CRF-008's metrics don't measure them); a tool that enforces them keeps them from drifting, and an exception that carries its reason keeps a rare real case possible without hiding it (CRF-001)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["owner, 2026-11-11", "owner, 2026-11-12", "ADR-0050", "ADR-0071"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Test-CodeShape.ps1 runs the kit's Kit.CodeShape tool in dotnet-ci.reusable.yml and fails on a breach outside generated code and outside a reasoned exception; tools/CodeShape/src/Kit.CodeShape/Limits.cs is the one source of the numbers, and tools/tests/Test-CodeShape.Tests.ps1 checks this statement against it; while this rule is a should, each finding is a warning on the pull request instead of a failure (ADR-0089, ADR-0090)"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-012
    statement: "Aim for at most ten subfolders per folder, files per folder, types per file, members per type and lines per method (the rule of ten); more is a reason to look for a split, not a defect."
    why: "Small units are easier to read, name and change; the owner chose ten as the number to aim for (owner, 2026-11-12, the rule-of-ten discussion). It isn't a named standard: the closest are Jeff Bay's Object Calisthenics (rule 6, keep all entities small), Rhyous's 10/100 principle and the c2 wiki's discussions of short methods. None of the five has a ceiling a tool enforces; CRF-011 (a should) caps the statements in a member, the members in a type and the lines in a file, above ten."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Aim for up to ten everywhere: folders, files per folder, members per type, lines per method"
        by: owner
        words: "I tend to aim for the \"rule of ten\" everywhere... I don't ever succeed- but I get close and that seems to make things easier for a human to read...\n\n\"10\"/\"ten\" meaning \"up to 10/ten\", btw...\n\nTen folders, ten files per folder, one type per file (but some developers don't subscribe to that and elect for up to ten types per file), ten members per type (or ten fields, ten properties, ten methods, ten events, etc.), ten lines per method, etc."
        said: "2026-11-12, kit session 90a76337"
      - part: "Ten types per file (his own aim is one; ten is what he said some developers choose), and more is a reason to look for a split, not a defect: an advisory rule code review reports as a Consider"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit, which proposed CRF-012 as an advisory rule)"
        words: "Yes, accept them"
    sources: ["owner, 2026-11-12"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review reports a unit over ten as a Consider, with the split it suggests"
    scope: core
    paths: ["**"]
  - id: CRF-013
    statement: "Wherever the tests run the app, they turn on the scope validation CRF-020 asks for, and registration validation too (ValidateScopes, ValidateOnBuild), in every environment they use, not only in Development, so a singleton that captures a scoped service, and a scoped service resolved from the root, fail a test; the app's own setting is left as it is."
    why: "A captured scoped service lives for the whole app, so one DbContext is shared across requests. ASP.NET Core validates both only in Development, and leaves them off elsewhere for performance; running the tests with validation on in every environment they use finds a misregistration before it ships, without changing the app's own setting."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Scope and registration validation (ValidateScopes, ValidateOnBuild) turned on as the gate for Microsoft's dependency injection guidelines"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit's proposal of a dependency injection rule with scope validation as the gate)"
        words: "Yes, accept them"
      - part: "Wherever the tests run the app, in every environment they use, not only in Development; the app's own setting is left as it is"
        by: agent
        approved: "2026-11-15, PR 81, merged in auto mode"
    sources: ["owner, 2026-11-13", "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines, retrieved 2026-11-17", "https://learn.microsoft.com/aspnet/core/fundamentals/minimal-apis?view=aspnetcore-10.0#validatescopes-and-validateonbuild, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: the sample's FunctionalTests host the app with ValidateScopes and ValidateOnBuild on in every environment they run it in (ApiHost)"
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared host checks (tools/AppTests/Functional), which tests/Directory.Build.props compiles into every *.FunctionalTests project, the sample's and an app's, which lists the app's hosts and starts each in its own part of AppHost, and each check runs once for each host (ADR-0081): DependencyInjectionTests checks that the host the checks start catches a singleton that captures a scoped service, and a scoped service resolved from the root, in Production; an app whose API, application, contracts or service defaults project has no such project fails TST-003's test matrix check (tools/Test-TestMatrix.ps1, ADR-0099), while a web UI host doesn't need one yet (GAP-052)"
      - kind: advisory
        in: [app]
        how: "that every other host the app's tests start validates too, which code review checks"
    scope: [web-api, blazor]
    paths: ["**/*.cs"]
  - id: CRF-014
    statement: "Different parts of an application should use encapsulation to insulate them from other parts of the application: an outside actor that wants to manipulate an object's state should do so through a well-defined function (or property setter), rather than having direct access to the object's private state."
    why: "Encapsulation lets a type change its internals without breaking the code that uses it. The same page's persistence ignorance is a principle with examples of violations, not a requirement; the kit's form of it is CRF-021, a preference."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    diagnostics: [CA1051, CA1002, CA2227]
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "If an outside actor wants to manipulate the state of the object, it should do so through a well-defined function (or property setter), rather than having direct access to the private state of the object."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Different parts of an application should use encapsulation to insulate them from other parts of the application."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: CA1051 (no visible instance fields) and CA1002 (no List<T> in a member's signature: property, return type or parameter), on internal types too (STY-009), and CA2227 (collection properties are read-only), on public types only, all on through AnalysisLevel latest-all; STY-009, a must, lists the same three diagnostics, so they stay errors (ADR-0090 decision 13)"
      - kind: advisory
        in: [kit, app]
        how: "code review checks what the analyzers can't: an outside actor that reaches an object's private state other than through a function or property setter, such as a mutable field or collection handed out by a getter"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-015
    statement: "An application should avoid specifying behavior related to a particular concept in multiple places (DRY): rather than duplicating logic, encapsulate it in one programming construct that is the single authority over that behavior, and have every other part that needs it use that construct. Avoid binding together behavior that is only coincidentally repetitive."
    why: "A change in requirements will need the behavior changed, and one copy will likely be missed, so the system behaves inconsistently; two constants with the same value but different meanings stay two constants. CRF-003 is the kit's wider form, with its duplication check."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    unconditional: "'any other part of the application that requires this behavior' is about the code, not which apps the rule holds for"
    ratified: "owner, 2026-11-08"
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "The application should avoid specifying behavior related to a particular concept in multiple places as this practice is a frequent source of errors."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Rather than duplicating logic, encapsulate it in a programming construct. Make this construct the single authority over this behavior, and have any other part of the application that requires this behavior use the new construct."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Avoid binding together behavior that is only coincidentally repetitive."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Duplication is always preferable to coupling to the wrong abstraction."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks it; CRF-003's duplication check covers repeated C# tokens"
    scope: core
    paths: ["**"]
  - id: CRF-016
    statement: "Objects should have only one responsibility and only one reason to change (single responsibility). The direction of dependency within an application should be toward abstraction, not implementation details (dependency inversion). Methods and classes should explicitly require any collaborating objects they need in order to function correctly (explicit dependencies)."
    why: "Each keeps a change local and the code honest about what it needs. CRF-005 is the kit's fuller SOLID, with open-closed, Liskov substitution and interface segregation."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-08"
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "It states that objects should have only one responsibility and that they should have only one reason to change."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "The direction of dependency within the application should be in the direction of abstraction, not implementation details."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Methods and classes should explicitly require any collaborating objects they need in order to function correctly."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "CA1506 and CA1501 (CRF-008) fail the build on a class with too many collaborators or too deep a hierarchy, which often signals a broken principle, but only code review can judge the principles themselves"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-017
    statement: "Software should be separated based on the kinds of work it performs (separation of concerns): ideally, business rules and logic should reside in a separate project, which should not depend on other projects in the application."
    why: "The page's reason: this separation helps ensure that the business model is easy to test and can evolve without being tightly coupled to low-level implementation details, and it also helps if infrastructure concerns depend on abstractions defined in the business layer. CRF-006 is the kit's form, with its architecture tests."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-08"
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "This principle asserts that software should be separated based on the kinds of work it performs."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Ideally, business rules and logic should reside in a separate project, which should not depend on other projects in the application."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "This separation helps ensure that the business model is easy to test and can evolve without being tightly coupled to low-level implementation details (it also helps if infrastructure concerns depend on abstractions defined in the business layer)."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared architecture tests (tools/AppTests/Architecture), LayerTests and SharedLibraryTests, fail when business code depends on infrastructure, UI or the API (CRF-006, ARC-001, ARC-003); ARC-001, ARC-003, CRF-006 and CRF-021, all musts, enforce the same tests, so a failure still fails (ADR-0090 decision 13)"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-018
    statement: "Use a maintained parser for the expected format, handle parsing failures, and validate the resulting values before business processing or storage; validate data from internal APIs, partner feeds, queues and stored records when it crosses a trust boundary."
    why: "An internal transport doesn't establish that a value meets the receiving component's rules. CRF-006 is the kit's form: validate where input enters, so the code inside can trust it; SEC-010 says how an API validates a request."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-08"
    sources: ["https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html, retrieved 2026-11-17"]
    quotes:
      - source: "https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html"
        retrieved: "2026-11-17"
        text: "Use a maintained parser for the expected format, handle parsing failures, and validate the resulting values before business processing or storage."
      - source: "https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html"
        retrieved: "2026-11-17"
        text: "Validate data from internal APIs, partner feeds, queues, and stored records when it crosses a trust boundary."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "validation at the boundary, checked by code review; for an API request, SEC-010's tests"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-019
    statement: "Avoid accessing or relying on the internal implementation details of the runtime and libraries, which is bad practice in general and not supported by .NET; don't assume any given nonpublic member in the BCL will always be present or will have a specific shape."
    why: "The .NET team occasionally modifies or removes nonpublic APIs in servicing releases. CRF-010 is the kit's wider form: every library, with a ban on the reflection routes in."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-08"
    sources: ["https://learn.microsoft.com/dotnet/standard/unsafe-code/best-practices, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/standard/unsafe-code/best-practices"
        retrieved: "2026-11-17"
        text: "Internal implementation details of the runtime and libraries"
      - source: "https://learn.microsoft.com/dotnet/standard/unsafe-code/best-practices"
        retrieved: "2026-11-17"
        text: "While accessing or relying on internal implementation details is bad practice in general (and not supported by .NET), it's worth calling out specific commonly observed cases."
      - source: "https://learn.microsoft.com/dotnet/standard/unsafe-code/best-practices"
        retrieved: "2026-11-17"
        text: "DON'T assume any given nonpublic member in the BCL will always be present or will have a specific shape. The .NET team does occasionally modify or remove nonpublic APIs in servicing releases."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: Microsoft.CodeAnalysis.BannedApiAnalyzers rejects the APIs in BannedSymbols.txt with RS0030 (CRF-010)"
    scope: core
    paths: ["**"]
  - id: CRF-020
    statement: "Avoid stateful, static classes and members; avoid direct instantiation of dependent classes within services; avoid static access to services; avoid the service locator pattern, and its variation of injecting a factory that resolves dependencies at run time; avoid calls to BuildServiceProvider when configuring services; enable scope validation to make sure the app doesn't have singletons that capture scoped services; and only use the singleton lifetime for services with their own state that is expensive to create or globally shared. Don't use these anti-patterns: disposable transient services captured by the container, async DI factories, a captive dependency (a longer-lived service holding a shorter-lived one captive), and a scoped service used as a singleton."
    why: "A captured scoped service lives for the whole app, so one DbContext is shared across requests, and a service locator hides what a class needs. CRF-005 and CRF-016 say how dependencies are passed in; CRF-013 is the kit's check that the tests validate scopes."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Avoid stateful, static classes and members."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Avoid direct instantiation of dependent classes within services."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Avoid static access to services."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Avoid using the service locator pattern."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Another service locator variation to avoid is injecting a factory that resolves dependencies at runtime."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Avoid calls to BuildServiceProvider when configuring services."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Enable scope validation to make sure the app doesn't have singletons that capture scoped services."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Only use singleton lifetime for services with their own state that is expensive to create or globally shared."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "In addition to the guidelines in this article, there are several anti-patterns you should avoid."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "These are example anti-patterns. Do not copy the code, do not use these patterns, and avoid these patterns at all costs."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Disposable transient services captured by container"
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Async DI factories can cause deadlocks"
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "The term \"captive dependency\", coined by Mark Seemann, refers to the misconfiguration of service lifetimes, where a longer-lived service holds a shorter-lived service captive."
      - source: "https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines"
        retrieved: "2026-11-17"
        text: "Scoped service as singleton"
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build, in ASP.NET Core projects: ASP0000 (no BuildServiceProvider while registering services), an ASP.NET Core analyzer at warning, which STY-004 makes an error; a worker or console app without ASP.NET Core doesn't get it, so code review checks there"
      - kind: advisory
        in: [kit, app]
        how: "code review checks the rest of the guidelines: no service locator, no factory that resolves dependencies at run time, no static access to services, and singletons only for shared or costly state"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-021
    statement: "Types keep their state behind members that keep it valid (encapsulation, which CRF-014 recommends), and the domain is persistence-ignorant, its code unaffected by the choice of persistence technology: a domain assembly references no persistence library (EF Core, ADO.NET), and its types carry no persistence attributes and no constructor only the database needs."
    why: "A type that guards its own state can't be put into an invalid one by a caller; Microsoft's page asks only, as a should, that state be changed through a function or property setter (CRF-014 stores that passage), so holding encapsulation at must and keeping state valid are the kit's tightening: an agent proposed an encapsulation rule in the 2026-11-13 rules audit, which the owner accepted, and wrote 'keep it valid' in PR 81 (2026-11-15), which an agent merged in auto mode. A domain that references a persistence library, or is shaped for one, can't be tested, or its storage changed, without it. Microsoft's architectural principles call persistence ignorance valuable, because the same business model can then be persisted in multiple ways, and list a required parameterless constructor and persistence-specific required attributes among its violations; the page states a principle, not a requirement, so making it one is the kit's: an agent proposed it, with no attributes for the database, in the same audit, which the owner accepted, and wrote the persistence library and constructor clauses in PR 81. CRF-014 is the page's encapsulation, which the analyzers gate."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Types keep their state behind their members, with no outside access to it (encapsulation, held at must where CRF-014 recommends it)"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit's proposal of encapsulation and persistence ignorance rules)"
        words: "Yes, accept them"
      - part: "The members that change a type's state keep it valid"
        by: agent
        approved: "2026-11-15, PR 81, merged in auto mode"
      - part: "The domain is persistence-ignorant, Microsoft's principle made a requirement: its types carry no persistence attributes"
        by: agent
        approved: "2026-11-13, kit session 90a76337 (the rules audit's proposal of encapsulation and persistence ignorance rules)"
        words: "Yes, accept them"
      - part: "A domain assembly references no persistence library (EF Core, ADO.NET), and its types have no constructor only the database needs"
        by: agent
        approved: "2026-11-15, PR 81, merged in auto mode"
    sources: ["owner, 2026-11-13", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Persistence ignorance (PI) refers to types that need to be persisted, but whose code is unaffected by the choice of persistence technology."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Persistence ignorance is valuable because it allows the same business model to be persisted in multiple ways, offering additional flexibility to the application."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Some examples of violations of this principle include:"
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "A required base class."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "A required interface implementation."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Classes responsible for saving themselves (such as the Active Record pattern)."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Required parameterless constructor."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Properties requiring virtual keyword."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "Persistence-specific required attributes."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-17"
        text: "The requirement that classes have any of the above features or behaviors adds coupling between the types to be persisted and the choice of persistence technology, making it more difficult to adopt new data access strategies in the future."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared architecture tests (tools/AppTests/Architecture), which tests/Directory.Build.props compiles into every *.Architecture.Tests project, the sample's and an app's, which names its assemblies by layer in its own part of AppLayers (ADR-0081): SharedLibraryTests fails if a domain assembly references EF Core or ADO.NET; an app with a layered project and no such project fails TST-003's test matrix check (tools/Test-TestMatrix.ps1, ADR-0099)"
      - kind: advisory
        in: [kit, app]
        how: "code review checks what the check misses: it sees only the assemblies the domain's compiled code references, and only EF Core's and ADO.NET; persistence attributes and a constructor only the database needs, in domain types, a setter that lets a caller break an invariant, and a settable collection property on an internal type (CA2227 checks public types only), are code review's alone"
    scope: core
    paths: ["**/*.cs", "**/*.csproj"]
---

# Craft

The owner treats his work as a craft, not a job (owner, 2026-11-08): good fundamentals, no workarounds, no settling for a suboptimal change, and the aim of perfection in everything. These rules hold in the kit and in every repo that uses it.

Where Microsoft's [Architectural principles](https://learn.microsoft.com/en-us/dotnet/architecture/modern-web-apps-azure/architectural-principles) covers a principle, it's the source: separation of concerns (CRF-017), encapsulation (CRF-014; no mutable global state is CRF-009's) and persistence ignorance (the kit's form is CRF-021), dependency inversion, explicit dependencies and single responsibility (CRF-016), and DRY (CRF-015). The kit's own forms, which go further, are CRF-003, CRF-005, CRF-006 and CRF-021. Validation at the boundary (CRF-018) is OWASP's, and the unsupported use of internals (CRF-019) and dependency injection (CRF-020) are Microsoft's other pages'.

## What each principle means here

- **Root causes (CRF-001, CRF-002).** A fix removes the cause; a workaround makes the symptom go away and leaves the cause in place. A safety net that stays, such as a retry around a call that shouldn't fail, is labelled as a safety net in the code, with the reason, so nobody mistakes it for the fix. An argument check on a public method (CA1062 asks for one) isn't a safety net either: it's part of the method's contract. A better design that has to wait is named and planned in the same PR, never left as "good enough".
- **DRY (CRF-003).** From *The Pragmatic Programmer* (Hunt and Thomas, tip 15): each piece of knowledge has one unambiguous, authoritative representation in the system. It's about knowledge, not text. Two constants with the same value but different meanings stay two constants; Microsoft's page puts it as "duplication is always preferable to coupling to the wrong abstraction".
- **KISS, YAGNI, no big design up front (CRF-004).** YAGNI ("you aren't gonna need it") comes from Extreme Programming. The simplest design means the simplest one that's fully correct, never the quickest one. How much structure a small app gets (modules, projects, patterns) is ARC-009's to settle, in `docs/standards/architecture.md`.
- **SOLID (CRF-005).** Robert C. Martin set out the principles around 2000 ("Design Principles and Design Patterns"); Michael Feathers coined the acronym later. Dependencies are explicit: a class asks for what it needs through its constructor, and a Minimal API handler through its parameters, as the sample's endpoints do. They point toward abstractions where the direction matters, from business code toward its own interfaces, never toward infrastructure; an interface with one implementation and no such reason is speculation (CRF-004). Martin's own page lists the principles: [Principles of OOD](https://web.archive.org/web/20220121055640/http://butunclebob.com/ArticleS.UncleBob.PrinciplesOfOod) (archived copy). The Liskov substitution principle is Barbara Liskov's (1987; with Jeannette Wing, "A behavioral notion of subtyping", 1994).
- **Separation of concerns and validation at the boundary (CRF-006).** Microsoft's and OWASP's words are CRF-017 and CRF-018, as shoulds; CRF-006 holds the separation at must and adds the rest. Business rules sit in projects that depend on no infrastructure (ARC-001). Input is checked where it enters, once; code inside trusts its types.
- **Dependencies and cohesion (CRF-007).** Martin's package principles (*Agile Software Development, Principles, Patterns, and Practices*, 2002): the acyclic dependencies, stable dependencies and stable abstractions principles for how components depend on each other, and the reuse/release equivalence, common closure and common reuse principles (REP, CCP, CRP) for what goes in a component. The same page of Martin's lists all six. Martin states them for packages, meaning deployable binaries such as a .dll, not namespaces. In .NET the build already rejects a cycle between projects: restore fails with [MSB4006](https://learn.microsoft.com/en-us/visualstudio/msbuild/errors/msb4006), a circular dependency in its target graph (measured with SDK 10.0.404). So the kit applies the acyclic dependencies principle to namespaces, where cycles can still form unnoticed.
- **Metric limits (CRF-008), and the limits no analyzer checks (CRF-011, a should).** See below.
- **STUPID (CRF-009).** William Durand's name (2013) for six habits that make code hard to change: Singleton, Tight coupling, Untestability, Premature optimization, Indescriptive naming, Duplication. Testability and deployability are design drivers: if a part can't be tested in isolation, the design changes, not the test.
- **The rule of ten (CRF-012).** A target, not a ceiling: ten subfolders, files, types, members or lines is where to start asking whether a unit does one thing. No tool enforces it; CRF-011 (a should) caps statements per member (30), members per type (20) and lines per file (400) above ten.
- **Dependency injection (CRF-020, CRF-013).** Microsoft's [guidelines](https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines) in short (CRF-020 has their wording): avoid resolving dependencies yourself, from `IServiceProvider`, a factory or a static; keep singletons for state that's shared or costly to create; and enable scope validation. The kit asks for dependencies in the constructor (CRF-005). ASP.NET Core checks them only in Development, so the sample's test host turns the checks on in every environment it runs the app in, and the app keeps Microsoft's setting.
- **Encapsulation and persistence ignorance (CRF-014, CRF-021).** From Microsoft's [architectural principles](https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles). The sample's `Bookmark` sets its state only through `Create`, which checks every part, and the domain project references no persistence library; Infrastructure maps it to the database.
- **Documented use (CRF-010, CRF-019).** Use each library, tool and service the way its documentation describes for the version in use. Where there's no documented way to do something, ask its authors for one; don't reach into its internals. The ban covers an app's own code too, since the analyzer can't tell whose type a call reaches. In an app's own code the way forward is to register each type explicitly, as the built-in container requires: Microsoft's dependency injection guidance registers each service by its type, and its [guidelines](https://learn.microsoft.com/en-us/dotnet/core/extensions/dependency-injection/guidelines) list convention-based (scanning) registration among the features the built-in container doesn't have. Making a type public is the way forward only when it belongs to a library's public API; in an executable project (the API, a worker), CA1515 keeps types internal. Against a library, a banned member has a public alternative, which its message names: for example, a dynamic `OrderBy` over an `IQueryable` builds its expression from `type.GetProperty(name)` and a `MethodInfo` taken from `typeof(Queryable).GetMethods()`, not from the by-name `Expression` factories.

## Checks

| Check | Where | What fails |
|---|---|---|
| CA1502, cyclomatic complexity | `.globalconfig` turns it on; `CodeMetricsConfig.txt` sets the limit | a method over the limit |
| CA1506, class coupling | same | a type or one of its members coupled to more types than its limit |
| CA1501, inheritance depth | same | a class deeper than the limit, counting base classes in its own module |
| CA1505, maintainability index | same | a type or one of its members under the limit |
| CA1509, the limits file itself | `.globalconfig` | an entry in `CodeMetricsConfig.txt` the rules can't read |
| The other rules `latest-all` leaves off | `.globalconfig` (which lists them), and `Directory.Build.props` for CA1017's `ComVisible(false)` and CA1014's `CLSCompliant(false)` | code that breaks one of them (STY-003) |
| RS0030, banned APIs | `BannedSymbols.txt`, read by `Microsoft.CodeAnalysis.BannedApiAnalyzers`, and `BannedSymbols.Pure.txt` too in a project that sets `PureAssembly` (ARC-008, ADR-0080) | `BindingFlags.NonPublic`, `[UnsafeAccessor]`, and the other routes into non-public members found so far; the file's other sections ban APIs for other rules, each naming its own (SEC-014, ARC-008, OPS-003, STY-011, STY-009); the pure file bans randomness, file, network, environment and process access |
| Duplicate code (CRF-003) | `tools/Test-Duplication.ps1`, which runs PMD's copy-paste detector (CPD) in `dotnet-ci.reusable.yml` | a run of tokens repeated in hand-written C#, ignoring using directives, attributes and runs of literals; ADR-0051 sets the length |
| Nesting, statements per member, file length, members per type, public types per file and LCOM4 (CRF-011, a should) | `tools/Test-CodeShape.ps1`, which runs the kit's Kit.CodeShape tool in `dotnet-ci.reusable.yml` | a member nested too deep or with too many statements, a file too long or with more than one public type, a type with too many members, or a type whose methods form more than one group that shares no state; it also reports STY-005's nullable rules (a `#nullable` directive, an unlabelled `!` outside a test project, a file marked generated that is neither one of EF Core's own migration files in `Migrations` nor a `.resx` file's designer) as `STY005` |
| Namespace cycles | the kit's shared `NamespaceCycleTests` (ArchUnitNET, tools/AppTests), compiled into the sample's and every app's Architecture.Tests (ADR-0081) | a cycle among each root namespace the app's assemblies share and the namespaces under it |
| Dependency injection validation (CRF-013) | the sample's FunctionalTests: `ApiHost` turns on ValidateScopes and ValidateOnBuild, and the kit's shared `DependencyInjectionTests` (tools/AppTests/Functional), compiled into the sample's and every app's FunctionalTests, proves they're on (ADR-0081) | a singleton that captures a scoped service, or a scoped service resolved from the root, in any environment the tests run the app in |
| ASP0000 (CRF-020) | ASP.NET Core's analyzers, at warning, in ASP.NET Core projects | a call to `BuildServiceProvider` while services are being registered |
| Persistence ignorance (CRF-021) | the kit's shared `SharedLibraryTests` (tools/AppTests), in the sample's and every app's Architecture.Tests | a domain assembly that references EF Core or ADO.NET |
| CA1051, CA1002, CA2227 (CRF-014) | `AnalysisLevel latest-all` | a visible instance field or a `List<T>` in a member's signature (property, return type, parameter), on public and internal types; a settable collection property, on public types only |

`CodeMetricsConfig.txt` is the one source of the limits; CRF-008 states them for readers, and a Pester test fails if the two disagree. `tools/CodeShape/src/Kit.CodeShape/Limits.cs` is the one source of CRF-011's six, checked against its statement the same way. `.globalconfig` is the one list of the rules `latest-all` leaves off and the kit turns on; each has a fixture in `tools/tests/BuildConfig.Tests.ps1`. CA1509 can only be turned on in a global config, which is why these rules live there and not in `.editorconfig`. All of them are on; for CA1014, `Directory.Build.props` declares every assembly not CLS-compliant (ADR-0049). ADR-0043 records the limits and why each is where it is.

**What the checks miss.** ValidateOnBuild doesn't check the dependencies of a service registered with a factory, nor open generics, and a scoped service resolved from the root is caught only on a path a test runs; code review checks those. CA2227 doesn't check internal types, so an app's settable collection properties (CA1515 makes its types internal) pass the build, and ASP0000 runs only in ASP.NET Core projects. The persistence check sees only the assemblies the domain's compiled code references, and only EF Core's and ADO.NET's: a `[Table]` attribute, an unused package reference, or Dapper, Npgsql or a MongoDB driver pass it. CA1502 doesn't count the arms of a switch expression (measured with SDK 10.0.404), so a long one passes. The ban stops the routes into internals found so far, not every route: a cast such as `(BindingFlags)32`, `Type.GetType`, `Assembly.GetType` or `Module.GetType` with an internal type's name, `Module.ResolveField`, `ResolveMethod` and the other `Resolve` methods with a metadata token, `Type.GetInterfaceMap` and `GetRuntimeInterfaceMap` still get through. So do `PropertyInfo.GetValue` through a private getter and `SetValue` through a private setter, `GetType()` on an instance of an internal type (one handed back through a public interface, say), and `Type.GetInterfaces` or `GetInterface`, which also return internal interfaces a public type implements. None of these four can be banned without blocking their public use. CPD finds repeated code, not repeated knowledge: a rule stated in two shapes passes, and so does duplication in docs, config and scripts. For C# it can't ignore names or literals, so a copy with its variables renamed or its numbers changed, the commonest copy-paste, passes too. CPD takes any comment holding `CPD-OFF` as the start of a region, with or without a reason, and one with no `CPD-ON` runs to the end of the file. It can't read some newer C# (a raw string literal, for one), so it skips such a file with a warning in the CI log. Code review checks all of these. ADR-0051 records how CPD is tuned. The code shape check reads the code with Roslyn, the C# compiler's own parser. It works out what each name refers to (binding) only within a project's own files, with no package or project references, so a call it can't resolve counts as every member it could mean, or as none when nothing in view could match. It doesn't measure lambdas in field initializers, and it reads code under the SDK's implicit `#if` symbols (such as `NET10_0_OR_GREATER`) as if they weren't defined. The public type check counts only types the compiler sees as public, so in an executable project, where CA1515 makes types internal, it finds few. It and the member count compile each project's own files, so a partial type's parts are one type, a file-local type is its own, and a C# 14 extension block's members count toward its class; neither counts what a generator writes. Both reach test code: a test class's tests and helpers are its members, so one with more than 20 fails, and a test file that keeps a public xUnit fixture or `[CollectionDefinition]` class beside its test class declares two public types. Split the class by behavior, or move the fixture to its own file; the exception comment is for a real case. An app runs it on its own machine too, from `.kit/tools`, which builds the kit's tool from the source the export puts there (ADR-0078). ADR-0050 records how each limit is measured, and ADR-0071 the member and public type counts. Code in a `.razor` file reaches the compiler as generated code, so the metric analyzers, the code shape and duplicate code checks, and Stryker's mutation testing all skip it: an `@code` block of any size passes them. Keep logic in a `.razor.cs` code-behind file or a plain class, where every check reads it (ADR-0061).

**Exceptions.** Suppressing a metric or design rule for one member is a safety net under CRF-001: the suppression carries its reason (`Justification` on `[SuppressMessage]`, or a comment beside `#pragma warning disable`), and code review checks the reason holds. Raising a limit needs an ADR (CRF-008), and so does turning a rule off for a whole project (STY-003). RS0030 is never suppressed without an ADR, even for one member (CRF-010). The code shape check (CRF-011) has no analyzer to suppress, so its exception is a comment, `// CRF-011 exception: <reason>`, and where it sits says what it covers. As the last comment right before a member or type (before its attributes, with no blank line between), it covers that member, or that type's cohesion and member count but not its members (on any part of a partial type, the whole type); before a property, its accessors too. As the file's first comment, with a blank line below it, it covers the file's length, its public types and its top-level statements. A marker with no reason covers nothing. Generated code is skipped by the compiler's own test (an `<auto-generated>` header, or a name such as `.g.cs` or `.designer.cs`); unlike the analyzers, the check doesn't read `generated_code` in `.editorconfig`, so such a file takes the exception comment. Both checks skip generated code this way, but the code shape check reports a generated marker on any file but EF Core's own migration files in a `Migrations` folder and a `.resx` file's designer, under STY-005: a hand-written file mustn't be marked generated. Code that looks alike but changes for different reasons, which CRF-003 keeps apart, goes between `// CPD-OFF <reason>` and `// CPD-ON`, CPD's own markers; code review checks the reason.
