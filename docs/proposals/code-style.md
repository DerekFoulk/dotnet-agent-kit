---
topic: code-style
proposals:
  - id: STY-003
    statement: "Turn on every analyzer rule (AnalysisLevel latest-all, plus the root .globalconfig for the rules it leaves off); an opt-out needs an ADR."
    why: "Analyzer rules catch real defects. By default the SDK enables only some of its code-quality rules as build warnings in each .NET release; turning on all of them is an agent's proposal, first in an earlier project and then in the kit's brief (ADR-0009), and the owner's answers were bundled or blanket ones, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. The AnalysisLevel page only describes 'all' as an option. AnalysisLevel and the .globalconfig stay as build configuration, so the build still fails on every finding they turn on, and the authority rules whose analyzers they turn on are unaffected."
    strength: must
    sources: ["ADR-0009", "ADR-0043", "ADR-0049", "https://learn.microsoft.com/dotnet/core/project-sdk/msbuild-props#analysislevel, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/base-types/best-practices-regex, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/native-interop/best-practices, retrieved 2026-11-17"]
    origin:
      - part: "Every analyzer rule on: AnalysisLevel latest-all, plus the root .globalconfig for the rules it leaves off"
        by: agent
        proposed: "2026-10-27, StarCitizenCcuTool session 7d44c7a2"
      - part: "An opt-out needs an ADR"
        by: agent
        proposed: "2026-11-01, ADR-0009"
  - id: STY-008
    statement: "Every publicly visible type and member has an XML documentation comment, outside test projects."
    why: "A comment on the public surface is what IntelliSense and a reviewer read. An agent's C# conventions pass made it a gate, and the owner's answer bundled two items, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. Microsoft's page says which comment style describes a member, which STY-018 holds, not that every public member has one. GenerateDocumentationFile stays as build configuration, so the build still reports CS1591 for an undocumented public member, an error under STY-004."
    strength: must
    sources: ["ADR-0069"]
    origin:
      - part: "Every publicly visible type and member has an XML documentation comment"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the C# conventions pass"
      - part: "Test projects are left out"
        by: agent
        proposed: "2026-11-15, ADR-0069"
  - id: STY-009
    statement: "The Design, Naming and Usage analyzer rules, CA1815 and CA1819 check internal APIs as well as public and protected ones, and a struct whose members are all read-only is declared readonly (IDE0250)."
    why: "The Framework Design Guidelines pass found that 70 of the guidelines an analyzer gates rest on rules that check only public APIs by default, so they never reach an app, whose types CA1515 makes internal (ADR-0070). The owner's answer bundled three decisions, so under his policy (2026-11-29) it's a proposal until he adopts or drops it; the guidelines are written for public APIs. STY-010 holds the guidelines themselves, and STY-022 the generic collections. The .editorconfig's api_surface and IDE0250 settings stay as configuration, so CA1711, CA2225, CA1815, CA1819 and IDE0250 still fail the build, while CA1051, CA1002 and CA2227 warn under CRF-014."
    strength: must
    sources: ["ADR-0070", "https://learn.microsoft.com/dotnet/standard/design-guidelines/, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/code-quality-rule-options#api_surface, retrieved 2026-11-17"]
    origin:
      - part: "The Design, Naming and Usage rules, CA1815 and CA1819 check internal APIs too"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the Framework Design Guidelines pass (ADR-0070)"
      - part: "A struct whose members are all read-only is declared readonly (IDE0250)"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the Framework Design Guidelines pass (ADR-0070)"
  - id: STY-011
    statement: "Where code must block on a task with GetAwaiter().GetResult(), a comment says why; an async void event handler suppresses the threading analyzers' rule where it lives, with that reason: VSTHRD100 on a method, VSTHRD101 on a lambda (with #pragma warning disable, since a SuppressMessage attribute on a lambda compiles but doesn't suppress it); and a Task fired and forgotten on purpose is assigned to a discard, _ = ..., with a comment saying why."
    why: "Each says why where it lives, so a reader sees the exception is deliberate. An agent wrote these in the .NET best-practices pass and ADR-0076, and the owner's answers were blanket or bundled ones, so under his policy (2026-11-29) they're proposals until he adopts or drops them. STY-017 holds what Microsoft's pages say (no blocking, GetAwaiter().GetResult() where you must, async void only for event handlers, tasks awaited or kept, await inside a using), and the bans and threading analyzers now enforce it there."
    strength: must
    sources: ["ADR-0076"]
    origin:
      - part: "A GetAwaiter().GetResult() carries a comment saying why"
        by: agent
        proposed: "2026-11-16, kit session 90a76337, the .NET best-practices pass"
      - part: "An async void event handler suppresses VSTHRD100 or VSTHRD101 where it lives with the reason, by #pragma on a lambda"
        by: agent
        proposed: "2026-11-16, ADR-0076"
      - part: "Fire-and-forget assigns the Task to a discard with a comment saying why"
        by: agent
        proposed: "2026-11-16, kit session 90a76337, the .NET best-practices pass (GAP-045)"
  - id: STY-014
    statement: "An Async suffix isn't required on middleware's Invoke or a test method."
    why: "Neither is a method the app's own code calls, the description Microsoft's async page gives, but the page names only event handlers and web controller methods, which STY-007 holds. An agent added these two in answer to a review (ADR-0076, PR 95), so under the owner's policy (2026-11-29) they're a proposal until he adopts or drops them."
    strength: should
    sources: ["ADR-0076"]
    origin:
      - part: "No Async suffix is required on middleware's Invoke or a test method"
        by: agent
        proposed: "2026-11-16, PR 95"
  - id: STY-015
    statement: "Test projects (names ending in Tests) and the project BenchmarkDotNet generates for a run are left out of STY-008's XML documentation requirement."
    why: "A test class's name already says what it checks (ADR-0069); a comment on the public surface is what IntelliSense and a reviewer read, and a test project has none. The trace of 2026-11-29 found no words of the owner adopting this rule, so under his policy it's a proposal until he adopts or drops it. STY-008 is a proposal too, and leaves test projects out; this adds the project BenchmarkDotNet generates and the naming test, which Directory.Build.props applies as configuration."
    strength: should
    sources: ["ADR-0069"]
    origin:
      - part: "Test projects and BenchmarkDotNet's generated project are left out of the XML documentation requirement"
        by: agent
        proposed: "2026-11-15, PR 77"
  - id: STY-016
    statement: "Code review applies STY-010's Framework Design Guidelines themes to internal APIs too."
    why: "The guidelines are written for public APIs (STY-010); like STY-009, an agent proposed applying the themes to internal ones, since CA1515 makes an app's types internal. The owner's answer bundled three decisions, so under his policy (2026-11-29) it's a proposal until he adopts or drops it."
    strength: must
    sources: ["ADR-0070"]
    origin:
      - part: "Code review applies the Framework Design Guidelines themes to internal APIs too"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the Framework Design Guidelines pass"
  - id: STY-020
    statement: "The .editorconfig's naming rules (IDE1006) and primary constructors (IDE0290) are errors in every build, and a kit rule's strength decides a diagnostic over an authority's (ADR-0090 decision 16)."
    why: "Parts of STY-004 that agents wrote, so under the owner's policy (2026-11-29) they're proposals until he adopts or drops them. The first kept the build as it was when STY-014's configuration parts retired, though he ruled that the .editorconfig's settings are configuration, not rules; the second is the mechanism of ADR-0090 decision 16. STY-004 keeps his picks: warnings are errors, a should rule's diagnostic warns, and DOD-001 holds fixing or labelling each warning."
    strength: must
    sources: ["ADR-0090"]
    origin:
      - part: "IDE1006 and IDE0290 are errors in every build, through STY-004"
        by: agent
        proposed: "2026-11-29, kit session local_35834b75, when STY-014's configuration parts retired"
      - part: "A kit rule's strength decides a diagnostic over an authority's"
        by: agent
        proposed: "2026-11-29, ADR-0090 decision 16"
  - id: STY-021
    statement: "Outside a test project (a name ending in Tests), each null-forgiving operator (!, null!, default!) carries the comment // CRF-001 safety net: <reason> on its line or the line above; no file is marked as generated code (a generated name or an <auto-generated> comment) that a tool didn't write into source; EF Core's migrations, in a Migrations folder, may carry the marker and #nullable disable, and a .resx file's designer the marker."
    why: "The compiler treats a file marked as generated as nullable-disabled while its analyzers, the code shape check and the coverage gate skip it, so a marker on a hand-written file takes it out of all of them unseen; EF Core writes #nullable disable into every migration it generates. An agent wrote these in the C# guidance pass and the code shape check (PR 97), and the owner's answer was a blanket one, so under his policy (2026-11-29) they're a proposal until he adopts or drops them. STY-013 holds Microsoft's 'Use ! sparingly' and no #nullable directives, and STY-005 the test-project exemption he picked. tools/Test-CodeShape.ps1 reports a #nullable directive as STY013, a warning, and an unlabelled ! or a stray marker as STY021, which it skips with a notice while this is a proposal."
    strength: must
    origin:
      - part: "Outside a test project, each null-forgiving operator carries the safety-net comment"
        by: agent
        proposed: "2026-11-16, kit session 90a76337, the C# guidance pass"
      - part: "No file is marked as generated code that a tool didn't write into source"
        by: agent
        proposed: "2026-11-16, kit session 90a76337, the C# guidance pass"
      - part: "EF Core's migrations may carry the marker and #nullable disable, and a .resx designer the marker"
        by: agent
        proposed: "2026-11-16, PR 97"
  - id: STY-023
    statement: "Microsoft Learn's .NET and C# guidance that no analyzer checks is held by one advisory rule, and code review checks the themes docs/code-review.md lists."
    why: "The .NET best-practices pass (21 pages) found 67 of its 157 recommendations, and the C# pass (8 pages) 30 of its 67, are judgment no analyzer checks; an agent proposed one advisory rule for them, with the themes worth a reviewer's eye listed for code review, and the owner's answer was a blanket one, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. STY-012 keeps his own words, that code follows Microsoft Learn's guidance."
    strength: should
    origin:
      - part: "One advisory rule for the guidance no analyzer checks, with code review checking the themes docs/code-review.md lists"
        by: agent
        proposed: "2026-11-16, kit session 90a76337, the .NET best-practices pass"
---

# Code style proposals

Agents' proposals for `docs/standards/code-style.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
