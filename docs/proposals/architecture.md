---
topic: architecture
proposals:
  - id: ARC-001
    statement: "A web app is one deployable app; each distinct business area is a module with Domain, Application, Infrastructure, Presentation and Contracts projects; Application code is grouped by feature; and a project can deviate by ADR."
    why: "An agent's refinement of the Clean Architecture Microsoft describes (brief D8, ADR-0008): compiler-enforced boundaries keep change local, and a well-bounded module can later become its own service. The owner approved it only with PR 2; his words on Clean Architecture were openness and a question, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. What Microsoft says about Clean Architecture itself, the Application Core, Infrastructure and UI and the direction of their references, is ARC-016's, which the shared architecture tests' layer check now enforces; ARC-015 asks for an ADR for architectural decisions. The sample's module shape stays as code, and ARC-009 still sizes an app in these modules."
    strength: must
    sources: ["ADR-0008", "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures, retrieved 2026-11-17"]
    origin:
      - part: "A web app is one deployable app"
        by: agent
        proposed: "2026-11-01, the kit's brief D8 (ADR-0008)"
      - part: "Each distinct business area is a module with Domain, Application, Infrastructure, Presentation and Contracts projects"
        by: agent
        proposed: "2026-11-01, the kit's brief D8 (ADR-0008)"
      - part: "Application code is grouped by feature"
        by: agent
        proposed: "2026-11-01, the kit's brief D8 (ADR-0008)"
      - part: "A project can deviate by ADR"
        by: agent
        proposed: "2026-11-01, commit e3da95ee"
    scope: [web-api, blazor]
  - id: ARC-002
    statement: "Modules talk to each other only through their Contracts projects."
    why: "An agent's design (brief D8, ADR-0008), approved only with PR 2, so under the owner's policy (2026-11-29) it's a proposal until he adopts or drops it. Microsoft's architectural principles say bounded contexts communicate through programmatic interfaces rather than a shared database, which describes, and name no Contracts project. ARC-020 holds what they direct: each bounded context has its own persistence store, and a web app doesn't share its database with another app."
    strength: must
    sources: ["ADR-0008", "https://learn.microsoft.com/dotnet/architecture/microservices/architect-microservice-container-applications/data-sovereignty-per-microservice, retrieved 2026-11-17"]
    origin:
      - part: "Modules talk to each other only through their Contracts projects"
        by: agent
        proposed: "2026-11-01, the kit's brief D8 (ADR-0008)"
    scope: [web-api, blazor]
  - id: ARC-003
    statement: "Domain, Application, Contracts, API client and validation libraries, and view models, reference no UI or platform package."
    why: "Web and MAUI apps reuse the same libraries, and a UI reference would break that. No Microsoft page says it in these words: an agent wrote it (brief D8, ADR-0008), approved only with PR 2, so under the owner's policy (2026-11-29) it's a proposal until he adopts or drops it. ARC-017 holds what Microsoft's MVVM page says: in a .NET MAUI app, view models don't reference view types. The shared architecture tests' SharedLibraryTests still check it."
    strength: must
    sources: ["ADR-0008"]
    origin:
      - part: "Shared libraries, view models included, reference no UI or platform package"
        by: agent
        proposed: "2026-11-01, the kit's brief D8, code reuse (ADR-0008)"
  - id: ARC-005
    statement: "An ADR lives in docs/adr, is made from the template, and gives a recommendation and the pillars affected."
    why: "An agent's form for decision records (brief section 5, ADR-0016), approved only with PR 2, so under the owner's policy (2026-11-29) it's a proposal until he adopts or drops it. ARC-015 holds what the Well-Architected Framework asks, an ADR with the context, consequences and justifications, the tradeoffs and the rejected options, and Test-AdrSections now enforces it there; the write-adr skill and templates/adr keep the template."
    strength: must
    sources: ["ADR-0016"]
    origin:
      - part: "ADRs live in docs/adr, made from the template"
        by: agent
        proposed: "2026-11-01, the kit's brief section 5 (ADR-0016)"
      - part: "Each ADR gives a recommendation and the pillars affected"
        by: agent
        proposed: "2026-11-01, the kit's brief section 5 (ADR-0016)"
  - id: ARC-006
    statement: "Plans cover the five Well-Architected pillars (reliability, security with a short threat model where data or sign-in is touched, cost, operational excellence including observability, performance), plus accessibility, data and docs."
    why: "An agent's checklist for plans (brief D16, ADR-0016), approved only with PR 2. The owner asked agents to review Well-Architected's architect-role page and follow Microsoft's practices (STY-012 holds that wish), and asked whether one plan in an earlier project should include health checks and Application Insights; neither says every plan covers the pillars, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. The plan-checklist skill still lists it."
    strength: must
    sources: ["ADR-0016"]
    origin:
      - part: "Plans cover the five Well-Architected pillars"
        by: agent
        proposed: "2026-11-01, the kit's brief D16 (ADR-0016)"
      - part: "Operational excellence includes observability, such as health checks and telemetry"
        by: agent
        proposed: "2026-11-01, the kit's brief D16 (ADR-0016)"
      - part: "A short threat model where data or sign-in is touched, and accessibility, data and docs"
        by: agent
        proposed: "2026-11-01, the kit's brief D16 (ADR-0016)"
  - id: ARC-007
    statement: "Proofs of concept live in spikes/ and are never merged into production code as-is."
    why: "A spike answers a question; production code is rewritten test-first. An agent added it (brief section 5, ADR-0016), and the owner's answer to the rules audit was a blanket one, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. Well-Architected asks to validate high-risk or novel components with working code, which says nothing of where it lives."
    strength: must
    sources: ["ADR-0016"]
    origin:
      - part: "Proofs of concept live in spikes/"
        by: agent
        proposed: "2026-11-01, the kit's brief section 5 (ADR-0016)"
      - part: "They're never merged into production code as-is"
        by: agent
        proposed: "2026-11-01, the kit's brief section 5 (ADR-0016)"
  - id: ARC-008
    statement: "The TimeProvider is injected, and TimeProvider.System appears only where the app registers it, or where code must agree with a clock it can't inject, such as a test token the app checks against the system clock. Assemblies marked pure (core business logic, such as a module's Domain project, marked by setting the PureAssembly property to true in its .csproj) use no randomness, file, network, environment or process access except through values, streams, readers and writers their callers pass in, or abstractions of their own that are injected (never an HttpClient, even one passed in), and BannedSymbols.Pure.txt lists the APIs they may not call."
    why: "Pure logic gives deterministic tests. An agent proposed pure assemblies from an earlier project, the injected clock in the .NET best-practices pass, and the PureAssembly mark with the environment and process bans in ADR-0080; the owner answered each with a blanket yes, so under his policy (2026-11-29) they're proposals until he adopts or drops them. ARC-018 holds Microsoft's 'use TimeProvider or a similar type when retrieving the time', and BannedSymbols.txt's clock bans now enforce it there. BannedSymbols.Pure.txt and the PureAssembly wiring stay as build configuration, so the build still fails on them (RS0030)."
    strength: must
    sources: ["ADR-0080", "https://learn.microsoft.com/dotnet/core/extensions/best-practices-for-developing-world-ready-apps, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/datetime/choosing-between-datetime, retrieved 2026-11-15", "https://learn.microsoft.com/visualstudio/msbuild/build-process-overview#evaluation-phase, retrieved 2026-11-16"]
    origin:
      - part: "The TimeProvider is injected, and TimeProvider.System appears only where the app registers it or where code must agree with a clock it can't inject"
        by: agent
        proposed: "2026-11-16, kit session 90a76337, the .NET best-practices pass"
      - part: "Core business logic, marked pure, gets no hidden randomness, file or network access"
        by: agent
        proposed: "2026-11-01, the kit's brief section 7, an agent's idea from an earlier project"
      - part: "The PureAssembly property marks a pure assembly; it also uses no environment or process access, never an HttpClient, and BannedSymbols.Pure.txt lists the APIs it may not call"
        by: agent
        proposed: "2026-11-16, ADR-0080 (GAP-039)"
  - id: ARC-013
    statement: "Every repo keeps a Mermaid diagram of its modules and the dependencies between them in docs/architecture/modules.md, updated in the same PR as a change that adds a module, a project or a dependency."
    why: "A diagram as code is reviewed and versioned with the code it describes. Mermaid, the page and the same-PR update are an agent's, promised in ADR-0016 and proposed as a rule in the 2026-11-13 rules audit, whose answer was a blanket one; his requests for Mermaid were about the explainer, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. ARC-021 holds Microsoft's ask for architecture design diagrams, and Test-ArchitectureDiagram now enforces it there."
    strength: must
    sources: ["ADR-0016"]
    origin:
      - part: "Every repo keeps a Mermaid diagram of its modules and their dependencies in docs/architecture/modules.md"
        by: agent
        proposed: "2026-11-01, ADR-0016"
      - part: "It's updated in the same PR as a change that adds a module, a project or a dependency"
        by: agent
        proposed: "2026-11-01, ADR-0016"
  - id: ARC-022
    statement: "The .NET target is the latest stable LTS release; a non-LTS target, Blazor Hybrid for a mobile app, and microservices each need an ADR."
    why: "Parts of ARC-004 that agents wrote (ADR-0005, brief D5 and D8), approved only with PR 2, so under the owner's policy (2026-11-29) they're proposals until he adopts or drops them. His sentence about LTS described the SDK on his machine, not a target; his words on the target, the latest stable version, are SUP-005's, and the two differ whenever a standard-term release is current. ARC-004 keeps his native MAUI default, ARC-015 asks for a decision record for architectural decisions, and ARC-019 for a business requirement behind every design decision; Well-Architected's 'microservices aren't the best option for every application' describes and directs nothing."
    strength: must
    sources: ["ADR-0005", "ADR-0008", "https://learn.microsoft.com/azure/well-architected/reliability/simplify, retrieved 2026-11-17"]
    origin:
      - part: "The .NET target is the latest stable LTS release, so a non-LTS target is an exception"
        by: agent
        proposed: "2026-11-01, ADR-0005"
      - part: "A non-LTS target and Blazor Hybrid each need an ADR"
        by: agent
        proposed: "2026-11-01, the kit's brief D5 and D8 (ADR-0005, ADR-0008)"
      - part: "Microservices need an ADR"
        by: agent
        proposed: "2026-11-01, the kit's brief D8 (ADR-0008)"
  - id: ARC-024
    statement: "Every tool, service and tier starts on the industry-standard option while it's free for the app's use; the new-app intake asks for a monthly budget, $0 when unanswered; and a paid option gives its price's source and the date it was checked."
    why: "Parts of ARC-012 that agents wrote (brief D3, ADR-0058, the rules audit's C3), whose answer bundled two items, so under the owner's policy (2026-11-29) they're proposals until he adopts or drops them. His own words say not to let a later license cost decide, which isn't the same condition as free while it's free. ARC-012 keeps his words, and ARC-023 holds Well-Architected's 'ensure design choices work within the allocated budget'. templates/app-intake.json still asks the budget card, and tools/tests/KitIntake.Tests.ps1 still checks it and each price's source and date."
    strength: must
    sources: ["ADR-0058"]
    origin:
      - part: "The start is free while it's free for the app's use"
        by: agent
        proposed: "2026-11-01, the kit's brief D3"
      - part: "A paid option gives its price's source and the date it was checked"
        by: agent
        proposed: "2026-11-11, ADR-0058"
      - part: "The new-app intake asks for a monthly budget, $0 when unanswered"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the rules audit (C3)"
---

# Architecture proposals

Agents' proposals for `docs/standards/architecture.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
