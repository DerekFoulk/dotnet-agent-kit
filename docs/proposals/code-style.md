---
topic: code-style
proposals:
  - id: STY-015
    statement: "Test projects (names ending in Tests) and the project BenchmarkDotNet generates for a run are left out of STY-008's XML documentation requirement."
    why: "A test class's name already says what it checks (ADR-0069); a comment on the public surface is what IntelliSense and a reviewer read, and a test project has none. The trace of 2026-11-29 found no words of the owner adopting this rule, so under his policy it's a proposal until he adopts or drops it. STY-008 itself, which he approved, already leaves test projects out; this adds the project BenchmarkDotNet generates and the naming test, which Directory.Build.props applies as configuration."
    strength: should
    sources: ["ADR-0069"]
    origin:
      - part: "Test projects and BenchmarkDotNet's generated project are left out of the XML documentation requirement"
        by: agent
        proposed: "2026-11-15, PR 77"
---

# Code style proposals

Agents' proposals for `docs/standards/code-style.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
