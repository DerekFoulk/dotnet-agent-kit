# The kit's parts and how they depend on each other

ARC-021 asks for architecture design diagrams, proposal ARC-013 for this one of the kit's modules and their dependencies, here, and `tools/Test-ArchitectureDiagram.ps1` checks that it's there. Keeping it current is code review's job: a change that adds a part, or a dependency between parts, updates the diagram in the same PR.

## The kit

```mermaid
flowchart LR
    standards["docs/standards<br/>(the rules)"]
    adr["docs/adr"]
    rules["generated agent rules<br/>(.claude/rules, .github/instructions)"]
    tools["tools/<br/>(PowerShell checks and generators)"]
    codeshape["tools/CodeShape<br/>(Kit.CodeShape)"]
    settings[".claude/settings.json<br/>(permission rules and hooks)"]
    guard["the command guard, a Claude Code hook<br/>(tools/Invoke-CommandGuard.ps1 and KitCommandGuard.psm1, ADR-0077)"]
    ci[".github/workflows<br/>(kit-checks, app-checks, dotnet-ci)"]
    templates["templates/app"]
    sample["sample/<br/>(the Bookmarks app)"]
    webui["fixtures/WebUi"]
    apps["an app repo"]

    standards -->|cite| adr
    tools -->|Build-AgentRules reads| standards
    tools -->|writes| rules
    tools -->|runs| codeshape
    settings -->|Claude Code runs it before each shell call| guard
    guard -->|applies the ask rules of| settings
    ci -->|runs| tools
    ci -->|builds and tests| sample
    ci -->|builds and tests| webui
    tools -->|New-KitApp and Export-KitApp copy| templates
    templates --> apps
    tools -->|.kit/tools| apps
    codeshape -->|source, built in .kit| apps
    apptests["tools/AppTests<br/>(shared tests)"] -->|compiled into Architecture.Tests and FunctionalTests| sample
    apptests -->|compiled into E2E.Tests| webui
    apptests -->|.kit/tools/AppTests| apps
    sample -->|ServiceDefaults template, .kit/templates| apps
    sqlserver["sample/tests/SqlServer<br/>(test database helper, image pin)"] -->|compiled into IntegrationTests and FunctionalTests| sample
    ci -->|reusable workflows| apps
    fresh["fresh apps<br/>(New-FreshApp: web-api, blazor)"]
    tools -->|New-FreshApp exports, with a probe| fresh
    sample -->|web-api probe| fresh
    webui -->|blazor probe| fresh
    ci -->|reusable workflows, app-bundle input| fresh
```

## The sample's layers

The sample is one module, as proposal ARC-001 describes. Each arrow is a project reference; `sample/tests/Bookmarks.Architecture.Tests`, which compiles the kit's shared architecture tests (`tools/AppTests`, ADR-0081), fails if a layer depends outward.

```mermaid
flowchart LR
    Api["Bookmarks.Api"] --> Application["Bookmarks.Application"]
    Api --> Infrastructure["Bookmarks.Infrastructure"]
    Api --> Contracts["Bookmarks.Contracts"]
    Api --> ServiceDefaults["Bookmarks.ServiceDefaults"]
    Infrastructure --> Application
    Application --> Domain["Bookmarks.Domain<br/>(pure: proposal ARC-008)"]
    Application --> Contracts
```
