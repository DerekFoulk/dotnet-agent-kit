---
topic: code-style
rules:
  - id: STY-001
    statement: "Follow the Microsoft .editorconfig baseline at the repo root; every rule it adopts is a warning (STY-004 makes warnings fail the build)."
    why: "The owner follows Microsoft's published conventions; when severities weren't enforced, about 185 violations were found late. The baseline is the dotnet/runtime repo's .editorconfig at a pinned commit; making each adopted rule a warning is the owner's choice, since that file sets most of them to suggestion. Retired 2026-11-29 (the owner's policy, ADR-0090 decision 17): the .editorconfig is the kit's configuration, started from dotnet/runtime's, and no rule comes from its settings (the owner, 2026-11-29: \"Let the .editorconfig be what it is, don't use any of them as 'rules'\"); a rule a setting matches has its own source, and the build still runs the settings (EnforceCodeStyleInBuild), which STY-004 fails on."
    layer: owner
    basis: preference
    status: retired
    sources: ["owner, 2026-10-27", "ADR-0009", "https://github.com/dotnet/runtime/blob/860eddba936f4a7e8a04cb12ee3bc54385216cab/.editorconfig, retrieved 2026-11-17"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "none: retired; the .editorconfig is configuration, and STY-004 fails the build on its settings"
    scope: core
    paths: ["**/*.cs", ".editorconfig"]
  - id: STY-002
    statement: "Don't use var when the type isn't apparent from the right side of the assignment, and don't assume the type is clear from a method name: a variable type is considered clear if it's a new operator, an explicit cast, or assignment to a literal value. Don't use implicit typing to determine the type of the loop variable in foreach loops."
    why: "Microsoft's C# coding conventions, quoted. A reader of the code may have no tooltip to show the type. The owner first ruled var out entirely (2026-10-27), then followed dotnet/runtime's narrower settings, which an agent proposed in the 2026-11-12 rules audit (var only for a new or a cast, never for a built-in type); on 2026-11-29 he chose Learn's convention itself instead (\"Yeah, I think that's good\"), so var with a literal, a built-in type included, is the author's choice. STY-019 holds the page's other half, when to use var."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-29"
    sources: ["https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-29"
        text: "Don't use var when the type isn't apparent from the right side of the assignment. Don't assume the type is clear from a method name. A variable type is considered clear if it's a new operator, an explicit cast, or assignment to a literal value."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-29"
        text: "Don't use implicit typing to determine the type of the loop variable in foreach loops."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: IDE0008 at warning wherever the type isn't apparent and isn't built in (csharp_style_var_elsewhere false:warning; csharp_style_var_when_type_is_apparent false:none, so var or the type is the author's choice where a new or a cast makes it clear); tools/tests/BuildConfig.Tests.ps1 (the UsesVar and HandWrittenInMigrations fixtures fail, the VarWhenApparent fixture, with a cast to string and a literal, builds)"
      - kind: advisory
        in: [kit, app]
        how: "code review checks built-in types: csharp_style_var_for_built_in_types is false:none, since its one option can't tell a literal, where the page allows var, from a method call, where it doesn't"
    scope: core
    paths: ["**/*.cs", ".editorconfig"]
  - id: STY-004
    statement: "Warnings are errors in every build, CI's included, except a diagnostic only should rules list, which stays a warning so CI shows it without failing; DOD-001 holds fixing or labelling each such warning before a pull request is done."
    why: "A warning nobody must fix becomes noise that hides the next real one. The owner chose to make warnings fail CI too (2026-11-04), chose that a should rule's check only warns (2026-11-28), and chose that each such warning is fixed or labelled before a pull request is done (2026-11-29), which DOD-001 holds. The rest moved to proposal STY-020, retired 2026-11-29 by his policy (ADR-0090 decision 17): that the .editorconfig's naming rules (IDE1006) and primary constructors (IDE0290) fail the build through this rule, and that a kit rule's strength decides a diagnostic over an authority's. So IDE1006 takes STY-007's should and warns, and IDE0290, which no rule lists, stays an error under TreatWarningsAsErrors."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Warnings are errors in every build, CI's included"
        by: agent
        words: "Yes, add it (Recommended)"
        approved: "2026-11-04, kit session 90a76337"
      - part: "A diagnostic whose rule is a should stays a warning, so CI shows it without failing"
        by: agent
        words: "Warn, Microsoft's degree"
        approved: "2026-11-28, kit session 90a76337"
      - part: "Each such warning is fixed or labelled before a pull request is done, as DOD-001 says"
        by: agent
        words: "Fix or label each (Recommended)"
        approved: "2026-11-29, kit session 90a76337"
    sources: ["ADR-0009", "owner, 2026-11-04", "owner, 2026-11-28", "owner, 2026-11-29"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: TreatWarningsAsErrors (compiler and NuGet warnings) and MSBuildTreatWarningsAsErrors (MSBuild task warnings), less the generated block in Directory.Build.props that keeps the diagnostics a should rule decides warnings (WarningsNotAsErrors and MSBuildWarningsNotAsErrors, which CI's -warnaserror keeps too); tools/tests/BuildConfig.Tests.ps1"
      - kind: gate
        in: [kit, app]
        how: "build: AnalysisLevel latest-all turns on the CA2xxx, CA3xxx and CA5xxx security rules, and this rule makes them errors; tools/tests/BuildConfig.Tests.ps1 has a failing fixture for CA5350, CA5351, CA5358, CA5359, CA5384, CA5390, CA5394, CA5397, CA2351 and SYSLIB0021 (moved from SEC-014, now a proposal, on 2026-11-29)"
    scope: core
    paths: ["Directory.Build.props"]
  - id: STY-005
    statement: "Outside a test project (a name ending in Tests), each null-forgiving operator (!, null!, default!) carries the comment // CRF-001 safety net: <reason> on its line or the line above, and test projects may use it unlabelled; no file is marked as generated code (a generated name or an <auto-generated> comment) that a tool didn't write into source, though EF Core's migrations, in a Migrations folder, may carry the marker and #nullable disable, and a .resx file's designer the marker. STY-013 holds nullable on in every project, with no #nullable directive."
    why: "Each ! is a place the compiler can no longer protect you, so a label says why it's safe there; a test's ! follows an assertion that checked the value, or passes null on purpose to test a guard. The compiler treats a file marked as generated as nullable-disabled while its analyzers, the code shape check and the coverage gate skip it, so a marker on a hand-written file takes it out of all of them unseen; EF Core writes #nullable disable into every migration it generates. An agent wrote these four parts (the C# guidance pass and PR 97, 2026-11-16). They're an agent rule, adopted by the owner 2026-11-30, layer pending (agent-rules ADR): the owner adopted them as agent rules, which a separate ADR will give a layer of their own; until then they stay enforced as before. Nullable on and no #nullable directive, which this rule used to restate, are STY-013's quotes."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Outside a test project, each null-forgiving operator carries the safety-net comment (agent rule, adopted by the owner 2026-11-30, layer pending (agent-rules ADR))"
        by: agent
        words: "Make it and the exemption 'agent rules'"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
      - part: "Test projects may use the null-forgiving operator without a safety-net label (agent rule, adopted by the owner 2026-11-30, layer pending (agent-rules ADR))"
        by: agent
        words: "Make it and the exemption 'agent rules'"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
      - part: "No file is marked as generated code that a tool didn't write into source (agent rule, adopted by the owner 2026-11-30, layer pending (agent-rules ADR))"
        by: agent
        words: "3 and 4 are acceptable for sure- as 'agent rules'"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
      - part: "EF Core's migrations may carry the marker and #nullable disable, and a .resx designer the marker (agent rule, adopted by the owner 2026-11-30, layer pending (agent-rules ADR))"
        by: agent
        words: "3 and 4 are acceptable for sure- as 'agent rules'"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-16", "owner, 2026-11-30"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Test-CodeShape.ps1, in dotnet-ci.reusable.yml's code shape step, reports an unlabelled null-forgiving operator outside a test project, and a file marked generated that is neither one of EF Core's migration files (<timestamp>_<Name>.cs, its Designer file and the model snapshot, in a Migrations folder) nor a .resx file's designer, as error STY005; Kit.CodeShape.Tests and tools/tests/Test-CodeShape.Tests.ps1 cover each rule"
    scope: core
    paths: ["**/*.cs"]
  - id: STY-006
    statement: "Don't loosen a kit rule in a repo's own .editorconfig; an exception needs an ADR."
    why: "An .editorconfig entry overrides settings shipped in a package, so local edits could quietly turn rules off. Retired 2026-11-29 (the owner's policy, ADR-0090 decision 17): it governs edits to the .editorconfig, which is configuration, not a source of rules (the owner, 2026-11-29)."
    layer: owner
    basis: preference
    status: retired
    sources: ["ADR-0009"]
    enforcement:
      - kind: advisory
        in: [app]
        how: "none: retired; the .editorconfig is configuration"
    scope: core
    paths: [".editorconfig"]
  - id: STY-007
    statement: "Naming: by convention, C# programs use PascalCase for type names, namespaces and all public members; use camelCase for method parameters and local variables, and the s_ prefix for private and internal static fields (the kit's .editorconfig names static readonly and thread-static fields differently); use the Async suffix for methods that return awaitable types, which doesn't necessarily apply to methods your code doesn't call explicitly, such as event handlers or web controller methods; use meaningful and descriptive names for variables, methods and classes; avoid abbreviations and acronyms in names, except widely known and accepted abbreviations; avoid single-letter names, except simple loop counters; and identifiers shouldn't contain two consecutive underscores. For code: use the using syntax that doesn't need braces, collection expressions to initialize collection types, a concise form of new when the variable type matches the object type, parentheses to make clauses in an expression apparent, a dedicated System.Threading.Lock as the lock object of a lock statement (in .NET 9 and C# 13 or later), && and || instead of & and | in comparisons, Func and Action instead of defining delegate types, a lambda for an event handler you don't need to remove later, int rather than unsigned types, string interpolation to concatenate short strings, a StringBuilder to append strings in loops, required properties instead of constructors to force initialization, static members called through the class name, and meaningful names for query variables; prefer raw string literals to escape sequences or verbatim strings. For layout: one statement and one declaration per line, at least one blank line between method and property definitions, and comments on a separate line, beginning with an uppercase letter and ending with a period."
    why: "The owner asked for the C# documentation's recommendations as rules (owner O7, 2026-11-12: \"adhere to all of the guidance provided by Microsoft Learn\"); the rules audit mapped both pages recommendation by recommendation and made every one an analyzer can check a gate. The identifier names page gives an internal static field the s_ prefix, which the kit's .editorconfig changes for static readonly fields."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    diagnostics: [IDE1006, IDE0063, IDE0300, IDE0301, IDE0302, IDE0303, IDE0304, IDE0305, IDE0090, IDE0047, IDE0048, IDE0330]
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/asynchronous-programming-patterns/task-based-asynchronous-pattern-tap, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/threading/managed-threading-best-practices, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "By convention, C# programs use PascalCase for type names, namespaces, and all public members."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "Use camel casing when naming local variables, including instances of a delegate type."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "When writing method parameters, use camel casing."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "When working with static fields that are private or internal, use the s_ prefix and for thread static use t_."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "Use meaningful and descriptive names for variables, methods, and classes."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "Avoid using abbreviations or acronyms in names, except for widely known and accepted abbreviations."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "Avoid using single-letter names, except for simple loop counters."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/identifier-names"
        retrieved: "2026-11-17"
        text: "Identifiers shouldn't contain two consecutive underscore (_) characters."
      - source: "https://learn.microsoft.com/dotnet/standard/asynchronous-programming-patterns/task-based-asynchronous-pattern-tap"
        retrieved: "2026-11-17"
        text: "Use the Async suffix for methods that return awaitable types."
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Certain methods that aren't explicitly called by your code (such as event handlers or web controller methods) don't necessarily apply in this scenario."
      - source: "https://learn.microsoft.com/dotnet/standard/threading/managed-threading-best-practices"
        retrieved: "2026-11-17"
        text: "In .NET 9 and C# 13 or later, use a dedicated System.Threading.Lock instance as your lock object with the C# lock statement."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use the new using syntax that doesn't require braces:"
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use collection expressions to initialize all collection types:"
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use one of the concise forms of object instantiation when the variable type matches the object type, as shown in the following declarations."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use parentheses to make clauses in an expression apparent, as shown in the following code."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use int rather than unsigned types."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use string interpolation to concatenate short strings, as shown in the following code."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "To append strings in loops, especially when you're working with large amounts of text, use a System.Text.StringBuilder object."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Prefer raw string literals to escape sequences or verbatim strings."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use required properties instead of constructors to force initialization of property values:"
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use Func<> and Action<> instead of defining delegate types."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use && instead of & and || instead of | when you perform comparisons, as shown in the following example."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use a lambda expression to define an event handler that you don't need to remove later:"
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Call static members by using the class name: ClassName.StaticMember."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Use meaningful names for query variables."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Write only one statement per line."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Write only one declaration per line."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Add at least one blank line between method definitions and property definitions."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Place the comment on a separate line, not at the end of a line of code."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "Begin comment text with an uppercase letter."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "End comment text with a period."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: .editorconfig's naming rules with IDE1006 at warning (the build reports a naming rule only at IDE1006's own severity), and IDE0063, IDE0300 to IDE0305, IDE0090, IDE0047, IDE0048 and IDE0330 at warning; tools/tests/BuildConfig.Tests.ps1 has a failing fixture for each; while this rule is a should, the diagnostics it lists that no must rule lists stay warnings, in the build and in CI (the generated block in Directory.Build.props, ADR-0090 decision 13), IDE1006 among them"
      - kind: advisory
        in: [kit, app]
        how: "the recommendations no analyzer checks, checked by code review: an Async suffix on a method that returns an awaitable, async or not, except where a framework or the pages say otherwise, such as an event handler or a web controller action (MVC trims the suffix, so nameof() in CreatedAtAction would name a missing action), and STY-014 proposes middleware's Invoke and test methods too; meaningful names, abbreviations only where widely known and accepted and single letters only for simple loop counters, no double underscore, int over unsigned types, string interpolation and StringBuilder in loops, raw string literals, required properties, Func and Action over custom delegates, && and || over & and |, lambdas for event handlers, static members through their declaring type, the LINQ guidance, one statement and one declaration per line, a blank line between members, and comments on their own line, starting with a capital letter and ending with a period"
    scope: core
    paths: ["**/*.cs", ".editorconfig"]
  - id: STY-010
    statement: "Classes and components that extend .NET should follow the Framework Design Guidelines."
    why: "The guidelines are organized as recommendations prefixed with Do, Consider, Avoid and Do not, and Microsoft warns that some of the information in them may be out of date. The owner asked for Microsoft Learn's guidance as rules (owner O7, 2026-11-12). The Framework Design Guidelines pass found 229 of their 369 guidelines are judgment no analyzer checks, and the owner accepted one advisory rule for them, with the themes worth a reviewer's eye in an app listed for code review (owner, 2026-11-13: \"Yes, accept them\"): exceptions, collections, parameters, naming, properties, events and operator overloads, in docs/code-review.md. The analyzers AnalysisLevel latest-all turns on check some guidelines in the build, as configuration. The guidelines are written for public APIs; STY-009 and STY-016, proposals since 2026-11-29, would apply them to internal ones too. The themes for libraries a kit app ships (versioning, extensibility, virtual and protected members) wait for the .NET library guidance pass."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-13"
    sources: ["https://learn.microsoft.com/dotnet/standard/design-guidelines/, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/exception-throwing, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/exceptions-and-performance, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/guidelines-for-collections, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/parameter-design, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/general-naming-conventions, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/property, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/event, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/design-guidelines/operator-overloads, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/"
        retrieved: "2026-11-17"
        text: "We recommend that you follow these design guidelines when developing classes and components that extend .NET."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/"
        retrieved: "2026-11-17"
        text: "The guidelines are organized as simple recommendations prefixed with the terms Do, Consider, Avoid, and Do not."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/"
        retrieved: "2026-11-17"
        text: "Some of the information in these guidelines may be out-of-date."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/exception-throwing"
        retrieved: "2026-11-17"
        text: "DO report execution failures by throwing exceptions."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/exceptions-and-performance"
        retrieved: "2026-11-17"
        text: "DO NOT use error codes because of concerns that exceptions might affect performance negatively."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/guidelines-for-collections"
        retrieved: "2026-11-17"
        text: "DO NOT use weakly typed collections in public APIs."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/parameter-design"
        retrieved: "2026-11-17"
        text: "DO use the least derived parameter type that provides the functionality required by the member."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/general-naming-conventions"
        retrieved: "2026-11-17"
        text: "DO favor readability over brevity."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/property"
        retrieved: "2026-11-17"
        text: "DO create get-only properties if the caller should not be able to change the value of the property."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/event"
        retrieved: "2026-11-17"
        text: "DO NOT pass null as the sender when raising a nonstatic event."
      - source: "https://learn.microsoft.com/dotnet/standard/design-guidelines/operator-overloads"
        retrieved: "2026-11-17"
        text: "AVOID defining operator overloads, except in types that should feel like primitive (built-in) types."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review: the reviewer agent checks the Framework Design Guidelines themes in docs/code-review.md and ranks a broken one Consider, or higher where it causes a defect"
    scope: core
    paths: ["**/*.cs"]
  - id: STY-012
    statement: "Code follows the guidance Microsoft Learn gives for C# and .NET, each recommendation at the strength its own page's words give."
    why: "The owner's own practice (2026-10-27), and his wish that the kit enforce the recommendations Microsoft's documentation gives. Where a quoted rule, an analyzer or a ban checks a recommendation, that is its source. It stays a must while he checks it (2026-11-29). The rest moved to proposal STY-023, retired 2026-11-29 by his policy (ADR-0090 decision 17): one advisory rule for what no analyzer checks, with code review checking the themes docs/code-review.md lists."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Code follows Microsoft Learn's .NET and C# guidance"
        by: owner
        words: "I also try to adhere to all of the guidance provided by Microsoft Learn."
        said: "2026-10-27, StarCitizenCcuTool session 7d44c7a2"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "owner, 2026-10-27", "owner, 2026-11-29", "https://learn.microsoft.com/dotnet/standard/exceptions/best-practices-for-exceptions, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/base-types/best-practices-strings, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/base-types/best-practices-display-data, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/base-types/best-practices-regex, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/core/extensions/best-practices-for-developing-world-ready-apps, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/threading/managed-threading-best-practices, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/asynchronous-programming-patterns/task-based-asynchronous-pattern-tap, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/asynchronous-programming-patterns/implementing-the-task-based-asynchronous-pattern, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/garbage-collection/implementing-dispose, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/garbage-collection/implementing-disposeasync, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/memory-and-spans/memory-t-usage-guidelines, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/datetime/choosing-between-datetime, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/core/extensions/options, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/fundamentals/exceptions/creating-and-throwing-exceptions, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/programming-guide/statements-expressions-operators/how-to-define-value-equality-for-a-type, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/fundamentals/types/records, retrieved 2026-11-17"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review: the reviewer agent checks the .NET best-practices and C# themes in docs/code-review.md and ranks a broken one as that list says"
    scope: core
    paths: ["**/*.cs"]
  - id: STY-013
    statement: "Choose Nullable enable for new projects and active projects where you want to protect against null reference exceptions. A project that migrated to nullable reference types ends with <Nullable>enable</Nullable> and no #nullable directives. Use the null-forgiving operator sparingly: prefer a null check, restructuring the code, or annotating the relevant API so the compiler reaches the right conclusion on its own."
    why: "The compiler then catches null misuse; each ! is a place it can no longer protect you. STY-005, an agent rule the owner adopted, is a stricter form (a labelled operator, no hand-marked generated files), and STY-005 lets test projects use the operator unlabelled."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    # The nullable warnings Microsoft Learn's 'Nullable reference type warnings' page lists, by code, since MSBuild's
    # MSBuildWarningsNotAsErrors doesn't read the compiler's nullable group (ADR-0090 decision 13):
    # https://learn.microsoft.com/dotnet/csharp/language-reference/compiler-messages/nullable-warnings retrieved 2026-11-28
    diagnostics: [CS8597, CS8598, CS8600, CS8601, CS8602, CS8603, CS8604, CS8605, CS8607, CS8608, CS8609, CS8610, CS8611, CS8612, CS8613, CS8614, CS8615, CS8616, CS8617, CS8618, CS8619, CS8620, CS8621, CS8622, CS8623, CS8624, CS8625, CS8628, CS8629, CS8631, CS8632, CS8633, CS8634, CS8636, CS8637, CS8639, CS8643, CS8644, CS8645, CS8650, CS8651, CS8655, CS8667, CS8668, CS8669, CS8670, CS8714, CS8762, CS8763, CS8764, CS8765, CS8766, CS8767, CS8768, CS8769, CS8770, CS8774, CS8775, CS8776, CS8777, CS8819, CS8824, CS8825, CS8847]
    ratified: "owner, 2026-11-16"
    sources: ["https://learn.microsoft.com/dotnet/csharp/language-reference/builtin-types/nullable-reference-types, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/advanced-topics/update-applications/nullable-migration-strategies, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/fundamentals/null-safety/nullable-reference-types, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/csharp/language-reference/builtin-types/nullable-reference-types"
        retrieved: "2026-11-17"
        text: "Choose enable for new projects and active projects where you want to protect against null reference exceptions."
      - source: "https://learn.microsoft.com/dotnet/csharp/advanced-topics/update-applications/nullable-migration-strategies"
        retrieved: "2026-11-17"
        text: "The end state is the same in every case: the project sets <Nullable>enable</Nullable> and contains no #nullable preprocessor directives."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/null-safety/nullable-reference-types"
        retrieved: "2026-11-17"
        text: "Use ! sparingly. Each occurrence is a place the compiler can no longer protect you. Prefer adding a null check, restructuring the code, or annotating the relevant API so the compiler reaches the right conclusion on its own."
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: Nullable enable; tools/tests/BuildConfig.Tests.ps1 (NullableViolation fixture); while this rule is a should, the nullable warnings it lists stay warnings, in the build and in CI (the generated block in Directory.Build.props, ADR-0090 decision 13)"
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Test-CodeShape.ps1, in dotnet-ci.reusable.yml's code shape step, reports a #nullable directive in any file but EF Core's own migration files (<timestamp>_<Name>.cs, its Designer file and the model snapshot, in a Migrations folder) as STY013; while this rule is a should, a finding is a warning (tools/rule-strength.json, ADR-0090 decision 13); Kit.CodeShape.Tests and tools/tests/Test-CodeShape.Tests.ps1 cover it"
    scope: core
    paths: ["**/*.cs", "Directory.Build.props"]
  - id: STY-017
    statement: "If a program needs the result of a task, write code that implements the await expression in a nonblocking manner: await instead of Task.Wait or Task.Result, await Task.WhenAny instead of Task.WaitAny, await Task.WhenAll instead of Task.WaitAll and await Task.Delay instead of Thread.Sleep. Synchronous blocking on asynchronous operations should be avoided whenever possible; where you must block synchronously, GetAwaiter().GetResult() is generally the preferred approach, and blocking with Wait() and Result is discouraged. Return async void only from event handlers; other methods that don't return a value should return a Task. Tasks returned from async methods should be awaited, or assigned to a variable for observation later; where a using expression holds a Task, add the await operator within it."
    why: "Blocking can deadlock under a synchronization context and ties up a thread the pool needs; Wait and Result also wrap the exception in an AggregateException, which GetAwaiter().GetResult() doesn't. An async void method can't be awaited, so its caller can't catch its exception, which is likely to bring the app down. CA1849 flags a blocking call only inside an async method, so a ban covers the rest, and the threading analyzers catch a dropped Task where CS4014, which looks only inside async methods, doesn't (ADR-0076). STY-011, a proposal since 2026-11-29, adds the kit's comments and suppression mechanics."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-16"
    sources: ["https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-return-types, retrieved 2026-11-17", "https://github.com/microsoft/vs-threading/blob/main/docfx/analyzers/VSTHRD107.md, retrieved 2026-11-25", "https://github.com/microsoft/vs-threading/blob/main/docfx/analyzers/VSTHRD110.md, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "If your program needs the result of a task, write code that implements the await expression in a nonblocking manner. Blocking the current thread as a means to wait synchronously for a Task item to complete can result in deadlocks and blocked context threads."
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Task scenario Current code Replace with 'await'"
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Retrieve the result of a background task Task.Wait or Task.Result await"
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Continue when any task completes Task.WaitAny await Task.WhenAny"
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Continue when all tasks complete Task.WaitAll await Task.WhenAll"
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Continue after some amount of time Thread.Sleep await Task.Delay"
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Synchronous blocking on asynchronous operations can lead to deadlocks and should be avoided whenever possible. The preferred solution is to use async/await throughout your call stack."
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "The GetAwaiter().GetResult() pattern is generally the preferred approach when you must block synchronously:"
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "You can use a blocking approach by calling Wait() and Result. However, this approach is discouraged because it wraps exceptions in AggregateException."
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-scenarios"
        retrieved: "2026-11-17"
        text: "Return 'async void' only from event handlers"
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-return-types"
        retrieved: "2026-11-17"
        text: "For methods other than event handlers that don't return a value, you should return a Task instead, because an async method that returns void can't be awaited."
      - source: "https://learn.microsoft.com/dotnet/csharp/asynchronous-programming/async-return-types"
        retrieved: "2026-11-17"
        text: "The caller of a void-returning async method can't catch exceptions thrown from the method. Such unhandled exceptions are likely to cause your application to fail."
      - source: "https://github.com/microsoft/vs-threading/blob/main/docfx/analyzers/VSTHRD110.md"
        retrieved: "2026-11-17"
        text: "Tasks returned from async methods should be awaited, or assigned to a variable for observation later."
      - source: "https://github.com/microsoft/vs-threading/blob/main/docfx/analyzers/VSTHRD107.md"
        retrieved: "2026-11-25"
        text: "Add the await operator within the using expression or variable initializer."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks it where the bans and analyzers don't reach: that each GetAwaiter().GetResult() is where await can't reach, that a VSTHRD100 or VSTHRD101 suppression is on an event handler, and that no using declaration holds a Task (using Task<Stream> stream = ...): VSTHRD107 checks only the using statement, and IDE0063 asks for the declaration"
      - kind: gate
        in: [kit, app]
        how: "build: BannedSymbols.txt bans every overload of Task.Wait, Task.WaitAll and Task.WaitAny, Task<T>.Result and Thread.Sleep (RS0030), and CA1849 flags a blocking call inside an async method; tools/tests/BuildConfig.Tests.ps1 has a failing fixture row for each banned call, a test that every public overload is listed, and a fixture that builds with GetAwaiter().GetResult(), the way out that needs no suppression; RS0030 is never suppressed without an ADR (CRF-010)"
      - kind: gate
        in: [kit, app]
        how: "build: Microsoft.VisualStudio.Threading.Analyzers, a global package reference, reports async void (VSTHRD100), an async lambda passed as a void delegate (VSTHRD101), a using statement over a Task (VSTHRD107) and a Task dropped in a method that isn't async (VSTHRD110), with its other rules off (ADR-0076), and the compiler reports a Task dropped in an async method (CS4014); tools/tests/BuildConfig.Tests.ps1 has a failing fixture for each"
    scope: core
    paths: ["**/*.cs", "BannedSymbols.txt", ".editorconfig", "Directory.Packages.props"]
  - id: STY-018
    statement: "For describing methods, classes, fields and all public members, use XML comments."
    why: "Microsoft's coding conventions page sets this among its comment styles: it says which kind of comment a description is, not which members need one. STY-008, an agent's proposal since 2026-11-29, would require one on every publicly visible type and member; the build still reports CS1591 for an undocumented one, as configuration (GenerateDocumentationFile)."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-17"
        text: "For describing methods, classes, fields, and all public members use XML comments."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that a comment describing a method, class, field or public member is an XML comment, not a // or /* */ one"
    scope: core
    paths: ["**/*.cs"]
  - id: STY-019
    statement: "Use implicit typing for local variables when the type of the variable is obvious from the right side of the assignment, and for the loop variable in for loops."
    why: "Microsoft's C# coding conventions, quoted: the other half of STY-002. Where the type is obvious, the page prefers var; the build leaves that case to the author (csharp_style_var_when_type_is_apparent false:none), since the same page also accepts a target-typed new (STY-007)."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-29"
    sources: ["https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-29"
        text: "Use implicit typing for local variables when the type of the variable is obvious from the right side of the assignment."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/coding-style/coding-conventions"
        retrieved: "2026-11-29"
        text: "Use implicit typing for the loop variable in for loops."
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review: no analyzer setting asks for var only where the type is obvious without also failing a target-typed new, which STY-007 asks for"
    scope: core
    paths: ["**/*.cs"]
  - id: STY-022
    statement: "The System.Collections.Generic namespace provides type-safe collection classes: always use them instead of nongeneric collections like ArrayList."
    why: "Microsoft's C# generics page says so: generic collections surface type errors at compile time instead of at run time, and avoid boxing value types. STY-010's \"DO NOT use weakly typed collections in public APIs\" covers public APIs only. Split from STY-009 on 2026-11-29 under the owner's policy for carried-over rules (ADR-0090 decision 17)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/csharp/fundamentals/types/generics, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/types/generics"
        retrieved: "2026-11-29"
        text: "The System.Collections.Generic namespace provides type-safe collection classes."
      - source: "https://learn.microsoft.com/dotnet/csharp/fundamentals/types/generics"
        retrieved: "2026-11-29"
        text: "Always use these collections instead of nongeneric collections like ArrayList"
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: BannedSymbols.txt bans ArrayList, Hashtable and the non-generic Queue and Stack (RS0030) wherever code creates or calls one (a parameter or field typed as one isn't flagged, since nothing can fill it); tools/tests/BuildConfig.Tests.ps1 has a failing fixture row for each"
    scope: core
    paths: ["**/*.cs", "BannedSymbols.txt"]
---

# Code style

Microsoft's own conventions, enforced by the build (ADR-0009). The root `.editorconfig` records its sources by commit SHA and retrieval date, and marks every deviation from them with `(kit)`. Agents' proposals the owner hasn't adopted in his own words, such as every analyzer rule on (STY-003) and XML documentation on every public member (STY-008), are in `docs/proposals/code-style.md` since 2026-11-29 (ADR-0090 decision 17); the build configuration behind them stays, so the build still fails on what it turns on. The safety-net label on each null-forgiving operator and the generated-marker check are STY-005's, agent rules the owner adopted on 2026-11-30.
