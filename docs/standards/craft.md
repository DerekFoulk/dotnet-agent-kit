---
topic: craft
rules:
  - id: CRF-001
    statement: "Never introduce a janky fix or a workaround: fix the root cause of every defect."
    why: "The owner asked never to introduce a janky fix or a work-around, and to enforce it always, in the kit and in every repo that uses it (2026-11-08); a workaround hides the defect it leaves behind. That a safety net that stays is labelled where it lives, with its reason, is an agent's clause, CRF-022: a proposal from 2026-11-29 by his policy (ADR-0090 decision 17), adopted as an agent rule on 2026-11-30 (ADR-0103)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Never introduce a janky fix or a workaround: fix the root cause of every defect"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.) AND do not ever introduce a janky fix, a \"work-around\" or otherwise \"settle\" for a suboptimal change. I want us to aim for perfection in everything we do. Whether or not doing so is \"worth it\" is up for debate- but I treat my work as a craft- not a job. I want you to do the same. Please remember that and enforce this always- in this thread, in the 'dotnet-agent-kit' and in the repos/projects that use the 'dotnet-agent-kit'..."
        said: "2026-11-08, kit session 90a76337 (queued message)"
    sources: ["owner, 2026-11-08"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "no tool can tell a fix from a workaround; the plan-checklist skill asks for the root cause, and code review checks it"
    scope: core
    paths: ["**"]
  - id: CRF-002
    statement: "Never \"settle\" for a suboptimal change; aim for perfection in everything we do."
    why: "The owner's words (2026-11-08): do not ever settle for a suboptimal change, and aim for perfection in everything, enforced always. Settling quietly is how a known defect becomes permanent. The exception an agent wrote, that a design known to be worse may ship if it's named, with the better design and why it waits, and planned in the same PR, is CRF-023: a proposal from 2026-11-29 by his policy (ADR-0090 decision 17), adopted as an agent rule on 2026-11-30 (ADR-0103)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Never settle for a suboptimal change; aim for perfection in everything we do"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.) AND do not ever introduce a janky fix, a \"work-around\" or otherwise \"settle\" for a suboptimal change. I want us to aim for perfection in everything we do. Whether or not doing so is \"worth it\" is up for debate- but I treat my work as a craft- not a job. I want you to do the same. Please remember that and enforce this always- in this thread, in the 'dotnet-agent-kit' and in the repos/projects that use the 'dotnet-agent-kit'..."
        said: "2026-11-08, kit session 90a76337 (queued message)"
    sources: ["owner, 2026-11-08"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "only a person or code review can know a better design exists; the PR template's 'For the owner' and 'Not verified' sections carry it"
    scope: core
    paths: ["**"]
  - id: CRF-003
    statement: "Follow DRY, one of the good fundamentals, always (CRF-015 holds Microsoft's guidance on it)."
    why: "The owner names DRY among the good fundamentals and asks to enforce them always (2026-11-08), and lists it again among his own preferences (2026-11-23). Microsoft's guidance on it is CRF-015, a should: avoid specifying behavior in multiple places, and avoid binding together behavior that is only coincidentally repetitive. The rest of the old statement, that every piece of knowledge has one authoritative source and every other place is generated from it, checked against it or points to it, is an agent's, now proposal CRF-024 (docs/proposals/craft.md), moved there on 2026-11-29 by his policy (ADR-0090 decision 17). The duplication check's length, 100 tokens, is the kit's own number (ADR-0051)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Follow DRY, one of the good fundamentals, always"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.) AND do not ever introduce a janky fix, a \"work-around\" or otherwise \"settle\" for a suboptimal change. I want us to aim for perfection in everything we do. Whether or not doing so is \"worth it\" is up for debate- but I treat my work as a craft- not a job. I want you to do the same. Please remember that and enforce this always- in this thread, in the 'dotnet-agent-kit' and in the repos/projects that use the 'dotnet-agent-kit'..."
        said: "2026-11-08, kit session 90a76337 (queued message)"
      - part: "DRY is one of his own preferences the kit keeps as a rule"
        by: owner
        words: "I am curious: we still have \"rules\" for the things that were my preferences (or whatever we labeled them as), right? Like SOLID, DRY, KISS, YAGNI (or whatever that last one is)?"
        said: "2026-11-23, kit session 90a76337 (queued message)"
    sources: ["owner, 2026-11-08", "owner, 2026-11-23", "ADR-0051"]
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
    statement: "Keep it simple (KISS), and don't build what isn't needed yet (YAGNI)."
    why: "KISS is one of the good fundamentals the owner asks to enforce always (2026-11-08), and he names YAGNI among his own preferences (2026-11-23). YAGNI, \"you aren't gonna need it\", comes from Extreme Programming: no speculative layer, option or abstraction. The rest of the old statement, no big design up front, the simplest design that's fully correct (never a simpler one that's less correct), and ARC-009's say over an app's structure, is an agent's, now proposal CRF-025 (docs/proposals/craft.md), moved there on 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Keep it simple (KISS)"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.) AND do not ever introduce a janky fix, a \"work-around\" or otherwise \"settle\" for a suboptimal change. I want us to aim for perfection in everything we do. Whether or not doing so is \"worth it\" is up for debate- but I treat my work as a craft- not a job. I want you to do the same. Please remember that and enforce this always- in this thread, in the 'dotnet-agent-kit' and in the repos/projects that use the 'dotnet-agent-kit'..."
        said: "2026-11-08, kit session 90a76337 (queued message)"
      - part: "Don't build what isn't needed yet (YAGNI)"
        by: owner
        words: "I am curious: we still have \"rules\" for the things that were my preferences (or whatever we labeled them as), right? Like SOLID, DRY, KISS, YAGNI (or whatever that last one is)?"
        said: "2026-11-23, kit session 90a76337 (queued message)"
    sources: ["owner, 2026-11-08", "owner, 2026-11-23", "https://martinfowler.com/bliki/Yagni.html, retrieved 2026-11-10"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "no tool can judge what a requirement needs; the plan-checklist skill asks, and code review checks"
    scope: core
    paths: ["**"]
  - id: CRF-005
    statement: "Classes follow SOLID: single responsibility, open-closed, Liskov substitution, interface segregation and dependency inversion (CRF-016 holds Microsoft's guidance on three of them)."
    why: "The owner names SOLID among the good fundamentals and asks to enforce them always (2026-11-08); the five names are what the acronym stands for. CRF-016 holds what Microsoft's page says of single responsibility, dependency inversion and explicit dependencies, as shoulds. The agent's definitions of open-closed, Liskov substitution and interface segregation, its clause that every dependency is passed in as a parameter and never points from business code to infrastructure, and its hold of CRF-016's three at must are now proposal CRF-026 (docs/proposals/craft.md), moved there on 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Classes follow SOLID: single responsibility, open-closed, Liskov substitution, interface segregation and dependency inversion"
        by: owner
        words: "One thing that is very important to me is that we use good fundamentals (SOLID, DRY, KISS (Keep It Simple Stupid), etc.) AND do not ever introduce a janky fix, a \"work-around\" or otherwise \"settle\" for a suboptimal change. I want us to aim for perfection in everything we do. Whether or not doing so is \"worth it\" is up for debate- but I treat my work as a craft- not a job. I want you to do the same. Please remember that and enforce this always- in this thread, in the 'dotnet-agent-kit' and in the repos/projects that use the 'dotnet-agent-kit'..."
        said: "2026-11-08, kit session 90a76337 (queued message)"
    sources: ["owner, 2026-11-08", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-17"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "CA1506 and CA1501 fail the build on a class with too many collaborators or too deep a hierarchy, which often signals a broken principle, but only code review can judge the principles themselves"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-010
    statement: "Use every third-party library, tool and service as its authors intend: as its official docs describe for the version in use, through its documented extension points, never by reflection into its internals (CRF-019 holds Microsoft's guidance for .NET's own)."
    why: "Internals and undocumented behavior change without notice in any release; the documented surface is what the authors promise to keep working. Holding every third-party library, tool and service to its authors' intent is the owner's ask, enforced however we can (2026-11-08); the wording and the banned-API analyzer as its gate are an agent's proposal of the same day, which he adopted. CRF-019 holds what Microsoft's unsafe-code guidance says of .NET's own internals. That lifting a ban in BannedSymbols.txt needs an ADR is an agent's, now proposal CRF-027 (docs/proposals/craft.md), moved there on 2026-11-29 by his policy (ADR-0090 decision 17). ADR-0043 records the design."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Use every third-party library, tool and service as its authors intend"
        by: owner
        words: "What do you think about enforcing (how ever we can) a rule that we use all 3rd party libraries, tools, etc. how the author intends us to?"
        said: "2026-11-08, kit session 90a76337 (queued message)"
      - part: "As its official docs describe for the version in use, through its documented extension points, never by reflection into its internals, with Microsoft's banned-API analyzer as the gate"
        by: agent
        words: "Yes, add whatever we need to to the craft PR. I don't know that #23 is \"the craft PR\" or not..."
        approved: "2026-11-08, kit session 90a76337 (his answer to the agent's proposal of the rule)"
    sources: ["owner, 2026-11-08", "ADR-0043", "https://learn.microsoft.com/dotnet/standard/unsafe-code/best-practices, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: Microsoft.CodeAnalysis.BannedApiAnalyzers rejects the APIs in BannedSymbols.txt (BindingFlags.NonPublic, UnsafeAccessor, and the routes found so far that reach non-public members without it) with RS0030 in every project (tools/tests/BuildConfig.Tests.ps1)"
      - kind: advisory
        in: [kit, app]
        how: "relying on behavior the official docs don't describe, checked by code review"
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
    statement: "Aim for the rule of ten: up to ten folders, ten files per folder, ten members per type and ten lines per method, and one type per file (up to ten for developers who prefer that)."
    why: "Small units are easier to read, name and change; the owner aims for ten everywhere, and says he doesn't always get there but gets close (2026-11-12). His words read as a should, and on 2026-11-30 he made it his personal preference rather than a kit default, so it's a should here until a developer's own preferences file (ADR-0091) can hold it. That more than ten is a reason to look for a split, not a defect, is an agent's framing, now proposal CRF-028 (docs/proposals/craft.md), moved there on 2026-11-29 by his policy (ADR-0090 decision 17). It isn't a named standard: the closest are Jeff Bay's Object Calisthenics (rule 6, keep all entities small), Rhyous's 10/100 principle and the c2 wiki's discussions of short methods. CRF-011 (a should) caps the statements in a member, the members in a type and the lines in a file, above ten."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    origin:
      - part: "Aim for up to ten everywhere: folders, files per folder, members per type, lines per method"
        by: owner
        words: "I tend to aim for the \"rule of ten\" everywhere... I don't ever succeed- but I get close and that seems to make things easier for a human to read...\n\n\"10\"/\"ten\" meaning \"up to 10/ten\", btw...\n\nTen folders, ten files per folder, one type per file (but some developers don't subscribe to that and elect for up to ten types per file), ten members per type (or ten fields, ten properties, ten methods, ten events, etc.), ten lines per method, etc."
        said: "2026-11-12, kit session 90a76337 (queued message)"
      - part: "One type per file, or up to ten for developers who prefer that"
        by: owner
        words: "one type per file (but some developers don't subscribe to that and elect for up to ten types per file)"
        said: "2026-11-12, kit session 90a76337 (queued message)"
      - part: "It's the owner's personal preference, a should, not a kit default"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-12", "owner, 2026-11-29"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review reports a unit over ten as a Consider, with the split it suggests"
    scope: core
    paths: ["**"]
  - id: CRF-014
    statement: "Different parts of an application should use encapsulation to insulate them from other parts of the application: an outside actor that wants to manipulate an object's state should do so through a well-defined function (or property setter), rather than having direct access to the object's private state."
    why: "Encapsulation lets a type change its internals without breaking the code that uses it. The same page's persistence ignorance is a principle with examples of violations, not a requirement; the kit's form of it is CRF-021, a proposal since 2026-11-29 (docs/proposals/craft.md)."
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
        how: "build: CA1051 (no visible instance fields) and CA1002 (no List<T> in a member's signature: property, return type or parameter), on internal types too (the .editorconfig's api_surface setting, proposal STY-009), and CA2227 (collection properties are read-only), on public types only, all on through AnalysisLevel latest-all; since STY-009 became a proposal on 2026-11-29, only this rule, a should, lists the three diagnostics, so they're build warnings (ADR-0090 decision 13)"
      - kind: advisory
        in: [kit, app]
        how: "code review checks what the analyzers can't: an outside actor that reaches an object's private state other than through a function or property setter, such as a mutable field or collection handed out by a getter, or a settable collection property on an internal type (CA2227 checks public types only)"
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
        how: "CA1506 and CA1501 fail the build on a class with too many collaborators or too deep a hierarchy, which often signals a broken principle, but only code review can judge the principles themselves"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-017
    statement: "Software should be separated based on the kinds of work it performs (separation of concerns): ideally, business rules and logic should reside in a separate project, which should not depend on other projects in the application."
    why: "The page's reason: this separation helps ensure that the business model is easy to test and can evolve without being tightly coupled to low-level implementation details, and it also helps if infrastructure concerns depend on abstractions defined in the business layer. CRF-006, a proposal since 2026-11-29 (docs/proposals/craft.md), is the kit's form."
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
        how: "ci: the kit's shared architecture tests (tools/AppTests/Architecture), LayerTests and SharedLibraryTests, fail when business code depends on infrastructure, UI or the API; ARC-016, a should, holds LayerTests too, and ARC-001, ARC-003, CRF-006 and CRF-021, which named the same tests, are proposals since 2026-11-29, so while this rule is a should, a failure is a warning once the tests' Rule traits name only should rules (ADR-0090 decision 13)"
    scope: core
    paths: ["**/*.cs"]
  - id: CRF-018
    statement: "Use a maintained parser for the expected format, handle parsing failures, and validate the resulting values before business processing or storage; validate data from internal APIs, partner feeds, queues and stored records when it crosses a trust boundary."
    why: "An internal transport doesn't establish that a value meets the receiving component's rules. CRF-006, a proposal since 2026-11-29 (docs/proposals/craft.md), is the kit's form: validate where input enters, so the code inside can trust it; SEC-010 says how an API validates a request."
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
    why: "A captured scoped service lives for the whole app, so one DbContext is shared across requests, and a service locator hides what a class needs. CRF-005 and CRF-016 say how dependencies are passed in. The tests' scope validation is this rule's gate; registration validation (ValidateOnBuild) in every environment the tests use is proposal CRF-013 (docs/proposals/craft.md)."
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
      - kind: gate
        in: [kit]
        how: "ci: the sample's FunctionalTests host the app with scope validation (ValidateScopes) on in every environment they run it in (ApiHost)"
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared host checks (tools/AppTests/Functional), which tests/Directory.Build.props compiles into every *.FunctionalTests project, the sample's and an app's, which lists the app's hosts and starts each in its own part of AppHost, and each check runs once for each host (ADR-0081): DependencyInjectionTests checks that the host the checks start catches a singleton that captures a scoped service, and a scoped service resolved from the root, in Production"
      - kind: advisory
        in: [kit, app]
        how: "code review checks the rest of the guidelines: no service locator, no factory that resolves dependencies at run time, no static access to services, and singletons only for shared or costly state"
    scope: core
    paths: ["**/*.cs"]
---

# Craft

The owner treats his work as a craft, not a job (owner, 2026-11-08): good fundamentals, no workarounds, no settling for a suboptimal change, and the aim of perfection in everything. These rules hold in the kit and in every repo that uses it.

Where Microsoft's [Architectural principles](https://learn.microsoft.com/en-us/dotnet/architecture/modern-web-apps-azure/architectural-principles) covers a principle, it's the source: separation of concerns (CRF-017), encapsulation (CRF-014) and persistence ignorance, dependency inversion, explicit dependencies and single responsibility (CRF-016), and DRY (CRF-015). The owner's own rules are CRF-001 to CRF-005, CRF-010 and CRF-012; since 2026-11-29 the parts an agent wrote, and CRF-006 to CRF-009, CRF-013 and CRF-021, are proposals in `docs/proposals/craft.md` (ADR-0090 decision 17), which no check enforces until he adopts one. Validation at the boundary (CRF-018) is OWASP's, and the unsupported use of internals (CRF-019) and dependency injection (CRF-020) are Microsoft's other pages'.

## What each principle means here

- **Root causes (CRF-001, CRF-002).** A fix removes the cause; a workaround makes the symptom go away and leaves the cause in place. Agent rule CRF-022 has a safety net that stays, such as a retry around a call that shouldn't fail, labelled as one in the code, with the reason, so nobody mistakes it for the fix. An argument check on a public method (CA1062 asks for one) isn't a safety net either: it's part of the method's contract. Agent rule CRF-023 lets a better design wait only if it's named and planned in the same PR; CRF-002 as the owner wrote it has no such exception.
- **DRY (CRF-003).** Proposal CRF-024 reads it as *The Pragmatic Programmer* does (Hunt and Thomas, tip 15): each piece of knowledge has one unambiguous, authoritative representation in the system, about knowledge, not text. Two constants with the same value but different meanings stay two constants; Microsoft's page puts it as "duplication is always preferable to coupling to the wrong abstraction".
- **KISS and YAGNI (CRF-004).** YAGNI ("you aren't gonna need it") comes from Extreme Programming. Proposal CRF-025 adds no big design up front, the simplest design that's fully correct, never the quickest one, and ARC-009's say over how much structure a small app gets (modules, projects, patterns), in `docs/standards/architecture.md`.
- **SOLID (CRF-005).** Robert C. Martin set out the principles around 2000 ("Design Principles and Design Patterns"); Michael Feathers coined the acronym later. The kit's definitions below are proposal CRF-026. Dependencies are explicit: a class asks for what it needs through its constructor, and a Minimal API handler through its parameters, as the sample's endpoints do. They point toward abstractions where the direction matters, from business code toward its own interfaces, never toward infrastructure; an interface with one implementation and no such reason is speculation (CRF-004). Martin's own page lists the principles: [Principles of OOD](https://web.archive.org/web/20220121055640/http://butunclebob.com/ArticleS.UncleBob.PrinciplesOfOod) (archived copy). The Liskov substitution principle is Barbara Liskov's (1987; with Jeannette Wing, "A behavioral notion of subtyping", 1994).
- **Separation of concerns and validation at the boundary (CRF-006).** Microsoft's and OWASP's words are CRF-017 and CRF-018, as shoulds; CRF-006, a proposal since 2026-11-29, would hold the separation at must and add the rest. Business rules sit in projects that depend on no infrastructure (ARC-016; ARC-001's module shape is a proposal). Input is checked where it enters, once; code inside trusts its types.
- **Dependencies and cohesion (CRF-007, a proposal since 2026-11-29).** Martin's package principles (*Agile Software Development, Principles, Patterns, and Practices*, 2002): the acyclic dependencies, stable dependencies and stable abstractions principles for how components depend on each other, and the reuse/release equivalence, common closure and common reuse principles (REP, CCP, CRP) for what goes in a component. The same page of Martin's lists all six. Martin states them for packages, meaning deployable binaries such as a .dll, not namespaces. In .NET the build already rejects a cycle between projects: restore fails with [MSB4006](https://learn.microsoft.com/en-us/visualstudio/msbuild/errors/msb4006), a circular dependency in its target graph (measured with SDK 10.0.404). So the kit applies the acyclic dependencies principle to namespaces, where cycles can still form unnoticed.
- **Metric limits (CRF-008, a proposal since 2026-11-29), and the limits no analyzer checks (CRF-011, a should).** See below.
- **STUPID (CRF-009, a proposal since 2026-11-29; its Singleton and Duplication are CRF-020's and CRF-015's).** William Durand's name (2013) for six habits that make code hard to change: Singleton, Tight coupling, Untestability, Premature optimization, Indescriptive naming, Duplication. Testability and deployability are design drivers: if a part can't be tested in isolation, the design changes, not the test.
- **The rule of ten (CRF-012).** A target, not a ceiling: ten folders, files, members or lines, and one type per file, is where to start asking whether a unit does one thing. No tool enforces it; CRF-011 (a should) caps statements per member (30), members per type (20) and lines per file (400) above ten.
- **Dependency injection (CRF-020, CRF-013).** Microsoft's [guidelines](https://learn.microsoft.com/dotnet/core/extensions/dependency-injection/guidelines) in short (CRF-020 has their wording): avoid resolving dependencies yourself, from `IServiceProvider`, a factory or a static; keep singletons for state that's shared or costly to create; and enable scope validation. The kit asks for dependencies in the constructor (CRF-005). ASP.NET Core checks them only in Development, so the sample's test host turns the checks on in every environment it runs the app in, and the app keeps Microsoft's setting; that design, with ValidateOnBuild, is proposal CRF-013.
- **Encapsulation and persistence ignorance (CRF-014; CRF-021, a proposal since 2026-11-29).** From Microsoft's [architectural principles](https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles). The sample's `Bookmark` sets its state only through `Create`, which checks every part, and the domain project references no persistence library; Infrastructure maps it to the database.
- **Documented use (CRF-010, CRF-019).** Use each library, tool and service the way its documentation describes for the version in use. Where there's no documented way to do something, ask its authors for one; don't reach into its internals. The ban covers an app's own code too, since the analyzer can't tell whose type a call reaches. In an app's own code the way forward is to register each type explicitly, as the built-in container requires: Microsoft's dependency injection guidance registers each service by its type, and its [guidelines](https://learn.microsoft.com/en-us/dotnet/core/extensions/dependency-injection/guidelines) list convention-based (scanning) registration among the features the built-in container doesn't have. Making a type public is the way forward only when it belongs to a library's public API; in an executable project (the API, a worker), CA1515 keeps types internal. Against a library, a banned member has a public alternative, which its message names: for example, a dynamic `OrderBy` over an `IQueryable` builds its expression from `type.GetProperty(name)` and a `MethodInfo` taken from `typeof(Queryable).GetMethods()`, not from the by-name `Expression` factories.

## Checks

| Check | Where | What fails |
|---|---|---|
| CA1502, cyclomatic complexity | `.globalconfig` turns it on; `CodeMetricsConfig.txt` sets the limit | a method over the limit |
| CA1506, class coupling | same | a type or one of its members coupled to more types than its limit |
| CA1501, inheritance depth | same | a class deeper than the limit, counting base classes in its own module |
| CA1505, maintainability index | same | a type or one of its members under the limit |
| CA1509, the limits file itself | `.globalconfig` | an entry in `CodeMetricsConfig.txt` the rules can't read |
| The other rules `latest-all` leaves off | `.globalconfig` (which lists them), and `Directory.Build.props` for CA1017's `ComVisible(false)` and CA1014's `CLSCompliant(false)` | code that breaks one of them (proposal STY-003) |
| RS0030, banned APIs | `BannedSymbols.txt`, read by `Microsoft.CodeAnalysis.BannedApiAnalyzers`, and `BannedSymbols.Pure.txt` too in a project that sets `PureAssembly` (ARC-008, ADR-0080) | `BindingFlags.NonPublic`, `[UnsafeAccessor]`, and the other routes into non-public members found so far; the file's other sections ban APIs for other rules, each naming its own (SEC-014, ARC-008, OPS-007, STY-011, STY-009); the pure file bans randomness, file, network, environment and process access |
| Duplicate code (CRF-003) | `tools/Test-Duplication.ps1`, which runs PMD's copy-paste detector (CPD) in `dotnet-ci.reusable.yml` | a run of tokens repeated in hand-written C#, ignoring using directives, attributes and runs of literals; ADR-0051 sets the length |
| Nesting, statements per member, file length, members per type, public types per file and LCOM4 (CRF-011, a should) | `tools/Test-CodeShape.ps1`, which runs the kit's Kit.CodeShape tool in `dotnet-ci.reusable.yml` | a member nested too deep or with too many statements, a file too long or with more than one public type, a type with too many members, or a type whose methods form more than one group that shares no state; it also reports the nullable rules: a `#nullable` directive as `STY013`, an unlabelled `!` outside a test project as `STY024`, and a file marked generated that is neither one of EF Core's own migration files in `Migrations` nor a `.resx` file's designer as `STY025` |
| Namespace cycles (CRF-007, a proposal; the test still fails until it's changed to warn) | the kit's shared `NamespaceCycleTests` (ArchUnitNET, tools/AppTests), compiled into the sample's and every app's Architecture.Tests (ADR-0081) | a cycle among each root namespace the app's assemblies share and the namespaces under it |
| Dependency injection validation (CRF-020; ValidateOnBuild is proposal CRF-013) | the sample's FunctionalTests: `ApiHost` turns on ValidateScopes and ValidateOnBuild, and the kit's shared `DependencyInjectionTests` (tools/AppTests/Functional), compiled into the sample's and every app's FunctionalTests, proves they're on (ADR-0081) | a singleton that captures a scoped service, or a scoped service resolved from the root, in any environment the tests run the app in |
| ASP0000 (CRF-020) | ASP.NET Core's analyzers, at warning, in ASP.NET Core projects | a call to `BuildServiceProvider` while services are being registered |
| Persistence ignorance (CRF-021, a proposal; the test still fails until it's changed to warn) | the kit's shared `SharedLibraryTests` (tools/AppTests), in the sample's and every app's Architecture.Tests | a domain assembly that references EF Core or ADO.NET |
| CA1051, CA1002, CA2227 (CRF-014, a should, so a build warning) | `AnalysisLevel latest-all` | a visible instance field or a `List<T>` in a member's signature (property, return type, parameter), on public and internal types; a settable collection property, on public types only |

`CodeMetricsConfig.txt` is the one source of the limits; CRF-008, a proposal since 2026-11-29 (`docs/proposals/craft.md`), states them for readers, and a Pester test fails if the two disagree. The build still fails on a breach: no rule lists the metric diagnostics, so they stay errors. `tools/CodeShape/src/Kit.CodeShape/Limits.cs` is the one source of CRF-011's six, checked against its statement the same way. `.globalconfig` is the one list of the rules `latest-all` leaves off and the kit turns on; each has a fixture in `tools/tests/BuildConfig.Tests.ps1`. CA1509 can only be turned on in a global config, which is why these rules live there and not in `.editorconfig`. All of them are on; for CA1014, `Directory.Build.props` declares every assembly not CLS-compliant (ADR-0049). ADR-0043 records the limits and why each is where it is.

**What the checks miss.** ValidateOnBuild doesn't check the dependencies of a service registered with a factory, nor open generics, and a scoped service resolved from the root is caught only on a path a test runs; code review checks those. CA2227 doesn't check internal types, so an app's settable collection properties (CA1515 makes its types internal) pass the build, and ASP0000 runs only in ASP.NET Core projects. The persistence check sees only the assemblies the domain's compiled code references, and only EF Core's and ADO.NET's: a `[Table]` attribute, an unused package reference, or Dapper, Npgsql or a MongoDB driver pass it. CA1502 doesn't count the arms of a switch expression (measured with SDK 10.0.404), so a long one passes. The ban stops the routes into internals found so far, not every route: a cast such as `(BindingFlags)32`, `Type.GetType`, `Assembly.GetType` or `Module.GetType` with an internal type's name, `Module.ResolveField`, `ResolveMethod` and the other `Resolve` methods with a metadata token, `Type.GetInterfaceMap` and `GetRuntimeInterfaceMap` still get through. So do `PropertyInfo.GetValue` through a private getter and `SetValue` through a private setter, `GetType()` on an instance of an internal type (one handed back through a public interface, say), and `Type.GetInterfaces` or `GetInterface`, which also return internal interfaces a public type implements. None of these four can be banned without blocking their public use. CPD finds repeated code, not repeated knowledge: a rule stated in two shapes passes, and so does duplication in docs, config and scripts. For C# it can't ignore names or literals, so a copy with its variables renamed or its numbers changed, the commonest copy-paste, passes too. CPD takes any comment holding `CPD-OFF` as the start of a region, with or without a reason, and one with no `CPD-ON` runs to the end of the file. It can't read some newer C# (a raw string literal, for one), so it skips such a file with a warning in the CI log. Code review checks all of these. ADR-0051 records how CPD is tuned. The code shape check reads the code with Roslyn, the C# compiler's own parser. It works out what each name refers to (binding) only within a project's own files, with no package or project references, so a call it can't resolve counts as every member it could mean, or as none when nothing in view could match. It doesn't measure lambdas in field initializers, and it reads code under the SDK's implicit `#if` symbols (such as `NET10_0_OR_GREATER`) as if they weren't defined. The public type check counts only types the compiler sees as public, so in an executable project, where CA1515 makes types internal, it finds few. It and the member count compile each project's own files, so a partial type's parts are one type, a file-local type is its own, and a C# 14 extension block's members count toward its class; neither counts what a generator writes. Both reach test code: a test class's tests and helpers are its members, so one with more than 20 fails, and a test file that keeps a public xUnit fixture or `[CollectionDefinition]` class beside its test class declares two public types. Split the class by behavior, or move the fixture to its own file; the exception comment is for a real case. An app runs it on its own machine too, from `.kit/tools`, which builds the kit's tool from the source the export puts there (ADR-0078). ADR-0050 records how each limit is measured, and ADR-0071 the member and public type counts. Code in a `.razor` file reaches the compiler as generated code, so the metric analyzers, the code shape and duplicate code checks, and Stryker's mutation testing all skip it: an `@code` block of any size passes them. Keep logic in a `.razor.cs` code-behind file or a plain class, where every check reads it (ADR-0061).

**Exceptions.** Suppressing a metric or design rule for one member is a safety net (agent rule CRF-022): the suppression carries its reason (`Justification` on `[SuppressMessage]`, or a comment beside `#pragma warning disable`), and code review checks the reason holds. Raising a limit needs an ADR (proposal CRF-008), and so does turning a rule off for a whole project (proposal STY-003). RS0030 is never suppressed without an ADR, even for one member (proposal CRF-027). The code shape check (CRF-011) has no analyzer to suppress, so its exception is a comment, `// CRF-011 exception: <reason>`, and where it sits says what it covers. As the last comment right before a member or type (before its attributes, with no blank line between), it covers that member, or that type's cohesion and member count but not its members (on any part of a partial type, the whole type); before a property, its accessors too. As the file's first comment, with a blank line below it, it covers the file's length, its public types and its top-level statements. A marker with no reason covers nothing. Generated code is skipped by the compiler's own test (an `<auto-generated>` header, or a name such as `.g.cs` or `.designer.cs`); unlike the analyzers, the check doesn't read `generated_code` in `.editorconfig`, so such a file takes the exception comment. Both checks skip generated code this way, but the code shape check reports a generated marker on any file but EF Core's own migration files in a `Migrations` folder and a `.resx` file's designer, under STY-025: a hand-written file mustn't be marked generated. Code that looks alike but changes for different reasons, which CRF-015 keeps apart, goes between `// CPD-OFF <reason>` and `// CPD-ON`, CPD's own markers; code review checks the reason.
