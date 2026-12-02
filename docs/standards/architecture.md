---
topic: architecture
rules:
  - id: ARC-004
    statement: "Mobile apps use .NET MAUI, not Blazor Hybrid, by default."
    why: "The owner's own preference, from his list of preferred tools (2026-10-26), stated as a default since he also wants the kit to serve Blazor Hybrid apps. It stays a must while he checks it (2026-11-29). The rest moved to proposal ARC-022: a latest stable LTS target, and an ADR for a non-LTS target, for Blazor Hybrid and for microservices, retired 2026-11-29 by his policy (ADR-0090 decision 17). His own words on the target, the latest stable version, are SUP-005's; ARC-015 asks for a decision record for architectural decisions, and ARC-019 for a business requirement behind every design decision."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Mobile apps are native .NET MAUI, not Blazor Hybrid"
        by: owner
        words: "Some other preferred tools of mine include ... and MAUI (not Blazor Hybrid (MAUI) for the mobile applications)."
        said: "2026-10-26, StarCitizenCcuTool session 7d44c7a2"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "owner, 2026-10-26", "owner, 2026-11-29", "ADR-0008"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "an architecture choice; code review checks that a mobile app is native .NET MAUI"
    scope: core
    paths: ["**"]
  - id: ARC-009
    statement: "Give an app only the structure today's requirements need: a web app starts with one ARC-001 module and gets another only for a second distinct business area (its own language, data and rules), never one per entity or feature; a console tool, a standalone worker or a library is one project and its tests, its concerns kept apart by namespace, until code another app must share or a boundary the compiler must enforce needs a second project (ARC-010 settles MAUI and desktop apps); every project, each of a module's five included, is created with its first real type, never before; and inside a module, aggregates, value objects, domain events, CQRS, a mediator, a generic repository or an interface that inverts no dependency come only with the requirement the plan names for each."
    why: "Microsoft's pages say not to use CQRS and DDD patterns everywhere and to justify every design decision with a business requirement (ARC-019); the sizes the kit gives, down to when a module or a project may exist, are its own (ADR-0052). An agent following ARC-001 to the letter can still build every layer and pattern for a tiny app (GAP-002)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    ratified: "owner, 2026-11-25"
    sources: ["ADR-0052", "ADR-0008"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: dotnet-ci.reusable.yml runs tools/Test-EmptyProjects.ps1, which fails on a C# project in the solution with no source of its own (C#, Razor or .proto files) or with the class library template's empty Class1 left in it; it's a must (owner, 2026-11-25), so each finding fails the check, and an app whose profile rules the rule out skips it (ADR-0089, ADR-0090)"
      - kind: advisory
        in: [kit, app]
        how: "the number of modules and the patterns inside them: the plan-checklist skill asks, and code review checks"
    scope: core
    paths: ["**"]
  - id: ARC-010
    statement: "In MAUI and desktop apps, view models and all other logic live in UI-independent libraries (ARC-003); a UI project, one that sets UseMaui, UseWPF, UseWindowsForms or UseWinUI, holds only views, platform code and startup wiring, no other project references it, and the coverage gate exempts it."
    why: "No plain test project can load a UI project, and Linux CI can't build one; with the logic in libraries it's tested and covered like any other code, and the UI project has nothing left to cover."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["ADR-0008", "ADR-0059", "https://learn.microsoft.com/dotnet/architecture/maui/mvvm, retrieved 2026-11-17"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Get-UiProject.ps1 fails when a project references a UI project (tools/tests/Get-UiProject.Tests.ps1), dotnet-ci.reusable.yml builds and tests every other project on Linux, and tools/Test-CoverageGate.ps1 exempts UI projects; while this rule is a should, each finding is a warning on the pull request instead of a failure (ADR-0089, ADR-0090)"
      - kind: advisory
        in: [kit, app]
        how: "that a UI project holds no logic, checked by code review"
    scope: [maui]
    paths: ["src/**", "**/*.csproj"]
  - id: ARC-011
    statement: "A desktop app is a .NET MAUI app (Windows and Mac Catalyst), the same stack as mobile: WinUI 3, WPF and Windows Forms aren't supported app types yet, so a desktop app on any of them, like any other app type the kit doesn't support, needs an ADR."
    why: "One UI stack across phone and desktop shares the most code and the kit's CI and rules. The kit supports three app types, web-api, blazor and maui (docs/standards/app-types.yml, ADR-0084); WinUI 3, WPF and Windows Forms aren't among them yet. ARC-014 holds what Microsoft recommends for a new Windows desktop app. The kit says \"WinUI 3\", never just \"WinUI\" (owner, 2026-11-17), because WinUI 2 is a different library, for UWP apps."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["ADR-0008", "ADR-0059", "owner, 2026-11-17"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "an architecture choice; code review checks a desktop app is .NET MAUI or has the ADR"
    scope: [maui]
    paths: ["**/*.csproj"]
  - id: ARC-014
    statement: "A new general-purpose Windows desktop app is recommended to use WinUI 3, the native UI framework delivered with the Windows App SDK; a team expecting to target several platforms should start with .NET MAUI or React Native for Desktop; .NET MAUI uses WinUI 3 when running on Windows."
    why: "The UI framework is the hardest choice to undo in a desktop app: asked whether a WinUI 3 app can later integrate .NET MAUI for cross-platform scenarios, Microsoft's FAQ answers \"Not at this time.\" ARC-011 holds the kit's own rule, which keeps desktop apps on .NET MAUI while WinUI 3 isn't a supported app type."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    unconditional: "'native apps that target the Windows desktop' describes what WinUI 3 builds; the statement carries its own condition, a new general-purpose Windows desktop app"
    sources: ["https://learn.microsoft.com/windows/apps/get-started/windows-developer-faq, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/maui/what-is-maui?view=net-maui-10.0, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/windows/apps/get-started/windows-developer-faq"
        retrieved: "2026-11-17"
        text: "If you're building a new general-purpose Windows desktop app, we recommend using WinUI 3."
      - source: "https://learn.microsoft.com/windows/apps/get-started/windows-developer-faq"
        retrieved: "2026-11-17"
        text: "WinUI 3 is the native UI framework delivered with the Windows App SDK."
      - source: "https://learn.microsoft.com/windows/apps/get-started/windows-developer-faq"
        retrieved: "2026-11-17"
        text: "Can I start with WinUI 3, and later integrate .NET MAUI if I eventually want to target cross-platform scenarios?"
      - source: "https://learn.microsoft.com/windows/apps/get-started/windows-developer-faq"
        retrieved: "2026-11-17"
        text: "Not at this time. Although .NET MAUI uses WinUI 3 when running on Windows, teams expecting to target multiple platforms should start with .NET MAUI or React Native for Desktop."
      - source: "https://learn.microsoft.com/dotnet/maui/what-is-maui?view=net-maui-10.0"
        retrieved: "2026-11-17"
        text: "Windows apps built using .NET MAUI use Windows UI 3 (WinUI 3) library to create native apps that target the Windows desktop."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "an architecture choice in the plan; code review checks the framework against the app's platforms"
    scope: [maui]
    paths: ["**/*.csproj"]
  - id: ARC-012
    statement: "Recommend the industry-standard option for each tool, service and tier (the best or most popular, what Microsoft recommends where it does), without letting a license cost that might come later decide it; never drop an option that costs money: show the free and the paid options, each paid one with its estimated price."
    why: "The owner's own words: pick the industry-standard, best, most popular option and don't worry about a license that might cost money later (2026-10-26); don't exclude options that cost money, and communicate which are free and which cost money (2026-11-11); default to the best option, what Microsoft recommends or the industry standard, and give an estimate for what requires payment (2026-11-12). The rest moved, retired 2026-11-29 by his policy (ADR-0090 decision 17): Well-Architected's 'Ensure design choices work within the allocated budget' to the quoted rule ARC-023, and the free-while-it's-free start, the new-app intake's monthly budget with $0 as its default, and the price's source and date to proposal ARC-024. Spending money stays SEC-003's."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Every tool, service and tier starts on the industry-standard (best, most popular) option, whatever a later license would cost"
        by: owner
        words: "If the concern is me having to pay for a license if my site gets popular and I start making money off of it- then (at that point) we can either switch libraries OR pay for a commercial license. Don't worry about that- tell me which option is the \"industry standard\", best, most popular- whatever."
        said: "2026-10-26, StarCitizenCcuTool session 7d44c7a2"
      - part: "An option that costs money is always offered, never dropped, with the free and the paid options told apart"
        by: owner
        words: "How much money? I don't want to completely exclude options that cost money. We should still offer them as an option to a kit user. Just somehow communicate free options and options that cost money."
        said: "2026-11-11, kit session 90a76337"
      - part: "The plan defaults to the best option (what Microsoft recommends or the industry standard), and a paid option comes with its estimated price"
        by: owner
        words: "Should we default to the \"best\" option (whatever you've established as being what Microsoft recommends and/or the industry-standard)? ... I'm wondering if we should go that route and just say if something requires payment of some kind (and provide an estimate). ... Offer a free and a paid version (and provide estimated costs?"
        said: "2026-11-12, kit session 90a76337"
    sources: ["owner, 2026-10-26", "owner, 2026-11-11", "owner, 2026-11-12", "ADR-0058"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "check: tools/tests/KitIntake.Tests.ps1 (tagged TST-007 and ARC-012) fails when a tool or priced option in templates/app-intake.json has no Free, Free tier or Paid label, or a paid one has no price; the same test also checks each price's source and date and that every default is Free, which ARC-024 proposes"
      - kind: advisory
        in: [kit, app]
        how: "recommending the industry-standard option, with the free and the paid options and each paid one's estimated price, is the plan's: the plan-checklist skill's Cost heading points here, and start-work's plan review checks it; spending stays the owner's call (SEC-003)"
    scope: core
    paths: ["**"]
  - id: ARC-015
    statement: "Maintain an architecture decision record (ADR) that captures the context, consequences, and justifications for architectural decisions, and document tradeoffs and rejected options."
    why: "Microsoft lists maintaining an ADR among the solution architect's responsibilities. ARC-005, a proposal since 2026-11-29, adds the kit's folder, template, recommendation and pillars affected."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "ADR-0016"
    sources: ["https://learn.microsoft.com/azure/well-architected/architect-role/fundamentals, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/azure/well-architected/architect-role/fundamentals"
        retrieved: "2026-11-17"
        text: "Maintain an architecture decision record (ADR) that captures the context, consequences, and justifications for architectural decisions. Document tradeoffs and rejected options."
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: kit-checks.reusable.yml runs tools/Test-AdrSections.ps1"
      - kind: gate
        in: [app]
        how: "ci: app-checks.reusable.yml runs tools/Test-AdrSections.ps1"
      - kind: advisory
        in: [kit, app]
        how: "code review checks that a significant decision has its ADR"
    scope: core
    paths: ["docs/adr/**"]
  - id: ARC-016
    statement: "ASP.NET Core's built-in use of and support for dependency injection makes Clean Architecture the most appropriate way to structure non-trivial monolithic applications. In it, the Application Core holds the business model, including the interfaces for operations performed using Infrastructure; Infrastructure's services should implement interfaces defined in the Application Core; and the UI project should reference the Application Core project, and its types should interact with infrastructure strictly through interfaces defined in Application Core."
    why: "Microsoft's modern web apps guide says so, for monolithic applications built on ASP.NET Core's dependency injection. ARC-001, a proposal since 2026-11-29, is an agent's module shape for it."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures"
        retrieved: "2026-11-17"
        text: "ASP.NET Core's built-in use of and support for dependency injection makes this architecture the most appropriate way to structure non-trivial monolithic applications."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures"
        retrieved: "2026-11-17"
        text: "The Application Core holds the business model, which includes entities, services, and interfaces. These interfaces include abstractions for operations that will be performed using Infrastructure, such as data access, file system access, network calls, etc."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures"
        retrieved: "2026-11-17"
        text: "These services should implement interfaces defined in the Application Core, and so Infrastructure should have a reference to the Application Core project."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/common-web-application-architectures"
        retrieved: "2026-11-17"
        text: "The user interface layer in an ASP.NET Core MVC application is the entry point for the application. This project should reference the Application Core project, and its types should interact with infrastructure strictly through interfaces defined in Application Core."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared architecture tests (tools/AppTests/Architecture), which tests/Directory.Build.props compiles into every *.Architecture.Tests project, the sample's and an app's, which names its assemblies by layer in its own part of AppLayers (ADR-0081): LayerTests fails when a domain, contracts, application or infrastructure assembly references one in a layer outside it"
      - kind: advisory
        in: [kit, app]
        how: "code review checks the shape"
    scope: [web-api, blazor]
    paths: ["src/**", "sample/**"]
  - id: ARC-017
    statement: "In a .NET MAUI app that uses MVVM, keep view models and views independent: don't reference view types, such as Button and ListView, from view models. Avoid enabling and disabling UI elements in the code-behind: enable and disable them by binding to view model properties instead."
    why: "Microsoft's MVVM page gives these as tips, so view models are tested in isolation."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/architecture/maui/mvvm, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/maui/mvvm"
        retrieved: "2026-11-17"
        text: "Keep view models and views independent."
      - source: "https://learn.microsoft.com/dotnet/architecture/maui/mvvm"
        retrieved: "2026-11-17"
        text: "Specifically, don't reference view types, such as Button and ListView, from view models."
      - source: "https://learn.microsoft.com/dotnet/architecture/maui/mvvm"
        retrieved: "2026-11-17"
        text: "Avoid enabling and disabling UI elements in the code-behind."
      - source: "https://learn.microsoft.com/dotnet/architecture/maui/mvvm"
        retrieved: "2026-11-17"
        text: "Therefore, enable and disable UI elements by binding to view model properties, rather than enabling and disabling them in code-behind."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks views and view models; ARC-010 keeps view models in libraries that can't reference a UI project"
    scope: [maui]
    paths: ["**/*ViewModel*.cs", "**/*.xaml.cs"]
  - id: ARC-018
    statement: "You should use TimeProvider or a similar type when retrieving the time."
    why: "Microsoft's world-ready apps page says so, to make dependencies explicit and testing easier. ARC-008, a proposal since 2026-11-29, adds an injected TimeProvider and the pure-assembly rules."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-16"
    sources: ["https://learn.microsoft.com/dotnet/core/extensions/best-practices-for-developing-world-ready-apps, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/core/extensions/best-practices-for-developing-world-ready-apps"
        retrieved: "2026-11-17"
        text: "You should also use TimeProvider or a similar type when retrieving the time."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: BannedSymbols.txt bans DateTime.Now, UtcNow and Today and DateTimeOffset.Now and UtcNow in every project (RS0030), and the compiler rejects the obsolete TimeZone (CS0618); tools/tests/BuildConfig.Tests.ps1 has a failing fixture row for each clock ban"
      - kind: advisory
        in: [kit, app]
        how: "code review checks what the bans can't see: Stopwatch or Environment.TickCount64 used as a clock, and Task.Delay or a Timer with no TimeProvider where a test should control the wait"
    scope: core
    paths: ["**/*.cs", "BannedSymbols.txt"]
  - id: ARC-019
    statement: "Justify every design decision with a business requirement, and avoid over-engineering as well as under-engineering. Don't use CQRS and DDD patterns everywhere."
    why: "Microsoft's Well-Architected simplicity page and its microservices guide say so; the guide adds that many subsystems are simpler and can be implemented more easily using simple CRUD services or another approach. Split from ARC-009, which gives the kit's own sizes (modules, projects, patterns) and gates empty projects."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    sources: ["https://learn.microsoft.com/azure/well-architected/reliability/simplify, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/architecture/microservices/microservice-ddd-cqrs-patterns/eshoponcontainers-cqrs-ddd-microservice, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/azure/well-architected/reliability/simplify"
        retrieved: "2026-11-17"
        text: "You must justify every design decision with a business requirement."
      - source: "https://learn.microsoft.com/azure/well-architected/reliability/simplify"
        retrieved: "2026-11-17"
        text: "Avoid overengineering or under-engineering your solution."
      - source: "https://learn.microsoft.com/dotnet/architecture/microservices/microservice-ddd-cqrs-patterns/eshoponcontainers-cqrs-ddd-microservice"
        retrieved: "2026-11-17"
        text: "Do not use CQRS and DDD patterns everywhere. Many subsystems, BCs, or microservices are simpler and can be implemented more easily using simple CRUD services or using another approach."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the plan-checklist skill asks for the requirement behind each component, and code review checks"
    scope: core
    paths: ["**"]
  - id: ARC-020
    statement: "Each bounded context should have exclusive access to its own persistence store, and at a minimum, individual web applications should strive to be their own bounded context, with their own persistence store for their business model, rather than sharing a database with other applications."
    why: "Microsoft's architectural principles give it under bounded contexts, which can then evolve independently. ARC-002, a proposal since 2026-11-29, adds that modules talk only through their Contracts projects."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    unconditional: "'individual web applications' are the app types the scope names, and 'each bounded context' is about how the code is divided, not a fact about which apps the rule holds for"
    sources: ["https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-29"
        text: "Each bounded context should ideally be free to choose its own names for concepts within it, and should have exclusive access to its own persistence store."
      - source: "https://learn.microsoft.com/dotnet/architecture/modern-web-apps-azure/architectural-principles"
        retrieved: "2026-11-29"
        text: "At a minimum, individual web applications should strive to be their own bounded context, with their own persistence store for their business model, rather than sharing a database with other applications."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that no module's Infrastructure maps another module's tables and that an app's connection strings name a database of its own; the sample has one module, so an ArchUnitNET test comes with the first app that has two"
    scope: [web-api, blazor]
    paths: ["src/**", "sample/**"]
  - id: ARC-021
    statement: "Create architecture design diagrams that illustrate all system design aspects, from a broad overview to detailed dimensions like network and identity."
    why: "Microsoft lists it among the solution architect's deliverables in the Well-Architected Framework. ARC-013, a proposal since 2026-11-29, adds the kit's own diagram: Mermaid, in docs/architecture/modules.md, updated with each change that adds a module, a project or a dependency."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/azure/well-architected/architect-role/fundamentals, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/azure/well-architected/architect-role/fundamentals"
        retrieved: "2026-11-29"
        text: "Create architecture design diagrams that illustrate all system design aspects, from a broad overview to detailed dimensions like network and identity."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Test-ArchitectureDiagram.ps1 fails when docs/architecture/modules.md is missing or has no non-empty ```mermaid block (kit-checks and app-checks); an app gets a starter page from templates/app"
      - kind: advisory
        in: [kit, app]
        how: "code review"
    scope: core
    paths: ["**"]
  - id: ARC-023
    statement: "Ensure design choices work within the allocated budget to meet the functional and nonfunctional requirements."
    why: "The Well-Architected Framework's cost optimization principles give it as an approach to designing with a cost-efficiency mindset: cost estimates forecast expenses against the budget and reveal hidden costs. Split from ARC-012 on 2026-11-29 under the owner's policy for carried-over rules (ADR-0090 decision 17); ARC-024 proposes the new-app intake's monthly budget, $0 when unanswered."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/azure/well-architected/cost-optimization/principles, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/azure/well-architected/cost-optimization/principles"
        retrieved: "2026-11-29"
        text: "Ensure design choices work within the allocated budget to meet the functional and nonfunctional requirements."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "a plan's choices against the app's budget: the plan-checklist skill's Cost heading asks, and start-work's plan review checks"
    scope: core
    paths: ["**"]
---

# Architecture

The defaults are Clean Architecture for web apps (ARC-016), and native MAUI with the MVVM Toolkit and Shell for mobile (ADR-0008, ARC-004). Architecture practice follows the Azure Well-Architected Framework (ADR-0016). Diagrams live as Mermaid in `docs/architecture/`, starting with `modules.md` (ARC-021's check; ARC-013 proposes keeping it current in the same PR as the change it describes).

## How much structure (ARC-009)

ARC-001, an agent's proposal since 2026-11-29 (`docs/proposals/architecture.md`), describes the module shape of a web app; ARC-009 sets how much of it to build, in four steps (ADR-0052):

1. **Modules.** A web app starts with one ARC-001 module. It gets a second only for a second distinct business area, one with its own language, data and rules (a bounded context, in domain-driven design's terms), never one per entity or feature.
2. **Projects outside ARC-001.** A console tool, a standalone worker or a library is one project and its tests (TST-003), with its concerns kept apart by namespace. It gets a second project only for code another app must share, or a boundary the compiler must enforce.
3. **No empty projects.** A project is created with its first real type, and that includes each of ARC-001's five module projects: ARC-009 reads them as a module's full shape, reached as each one's first type arrives, not a set to scaffold on day one. A one-module app with no other module to call it has no Contracts project yet (ARC-002, a proposal). `tools/Test-EmptyProjects.ps1` reports a C# project with no source of its own (C#, Razor or `.proto` files), and one that keeps `dotnet new classlib`'s empty `Class1`: it fails CI, since ARC-009 is a must (owner, 2026-11-25; ADR-0090).
4. **Patterns.** Inside a module, aggregates, value objects, domain events, CQRS, a mediator, a generic repository, or an interface that inverts no dependency (speculation, by CRF-004: see craft.md's SOLID notes) come only with the requirement the plan names for each. An interface that lets a test replace infrastructure does invert a dependency. A CRUD feature stays a simple endpoint, handler and data model.

MAUI and desktop apps keep ADR-0008's MVVM defaults, with the project structure below (ARC-010).

## MAUI and desktop apps

ADR-0059 sets how these are shaped and built.

- **Thin UI projects (ARC-010).** The UI project holds views (XAML and their code-behind), platform code and `MauiProgram`'s wiring. View models, commands, validation and everything else go in plain `net10.0` libraries, tested like any other. CommunityToolkit.Mvvm doesn't depend on a UI, so view models built with it live there too.
- **CI.** The shared .NET CI finds UI projects with `tools/Get-UiProject.ps1`. Linux builds and tests every other project through a solution filter. A `ui` job builds with zero warnings on Windows (the whole solution) and on macOS (all but the Windows-only UI projects), with the workloads restored at the workload set of the SDK in use (SUP-011). The required check waits for it. Tests stay on Linux, where Testcontainers' Linux containers work.
- **Lock files.** They're made on Windows, where a MAUI project targets every platform. macOS builds a subset, so it restores without locked mode, and `tools/Test-LockFileSubset.ps1` then fails unless each lock file matches the committed one for every framework it lists.
- **On your machine.** Install the MAUI workload at the same workload set CI uses: `dotnet workload install maui --version <the version dotnet --version prints>`. Visual Studio's installer manages its own workloads instead; either works for building.

## What Microsoft says, and what the kit adds

A rule with `basis: authority` says only what its cited page says, at the page's strength, and stores the sentence. ARC-014 (WinUI 3 or .NET MAUI for a new desktop app), ARC-015 (decision records), ARC-016 (Clean Architecture for non-trivial monoliths), ARC-017 (MAUI view models and views), ARC-018 (TimeProvider), ARC-019 (justify each decision, no CQRS or DDD everywhere), ARC-020 (a persistence store of its own for each bounded context and each web app), ARC-021 (architecture design diagrams) and ARC-023 (design choices within the budget) are those. The kit's own defaults sit beside them as preferences: ARC-004 (native MAUI for mobile), ARC-009 (how much structure), ARC-011 (desktop apps are .NET MAUI apps while WinUI 3, WPF and Windows Forms aren't supported types) and ARC-012 (the industry-standard option, with free and paid options shown).

Each kit default carried over from before the strength levels (ADR-0090) records in its `origin` where each part came from: the owner's own words, or an agent's part with his adopting words, when and where (ADR-0090 decision 17). The parts an agent wrote that he never adopted in his own words are proposals in `docs/proposals/architecture.md` since 2026-11-29: ARC-001 (the module shape), ARC-002 (modules talk through Contracts), ARC-003 (shared libraries reference no UI package), ARC-005 (the ADR template and its sections), ARC-006 (the plan checklist), ARC-007 (spikes), ARC-008 (the injected clock and pure assemblies), ARC-013 (the Mermaid module diagram), ARC-022 (the LTS target and the ADRs for exceptions) and ARC-024 (the budget card, and the price's source and date).

## Pending ratification

ARC-010 and ARC-011 were added in auto mode (ADR-0035), so they're `should` until you make one a `must`, and ARC-014, ARC-016, ARC-017 and ARC-019, new authority rules from 2026-11-17, have their pages' strength (ADR-0090), as do ARC-020, ARC-021 and ARC-023, split on 2026-11-29 from ARC-002, ARC-013 and ARC-012 under your policy for carried-over rules (ADR-0090 decision 17). You made ARC-009 a `must` on 2026-11-25, and ARC-004 stays a `must` while you check it (2026-11-29). On 2026-11-17 ARC-011 went back to sending every desktop app to .NET MAUI, because WinUI 3, WPF and Windows Forms aren't supported app types yet; ARC-014 holds Microsoft's recommendation of WinUI 3. The coverage gate's exemption is in force once this change merges, which needs your yes, since it changes a CI check (AGENTS.md, "Working modes").
