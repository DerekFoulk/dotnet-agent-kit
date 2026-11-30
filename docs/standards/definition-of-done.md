---
topic: definition-of-done
rules:
  - id: DOD-001
    statement: "Before a pull request is done, every build warning, including a should rule's finding that CI shows as a warning, is fixed or labelled where it lives as a reasoned exception, and nothing reaches main with a failing required check."
    why: "A shared, checkable meaning of done stops premature done reports. The owner chose that the main protection ruleset require CI's checks once they ran green (2026-11-02), that warnings from outside any project fail CI too (2026-11-04), and that before a PR is done an agent fixes or labels each warning (2026-11-29); on 2026-11-30 he made it a kit default, a must. The rest moved: every CI gate beyond the required checks, docs and ADRs in the same PR, and a failed should-rule test fixed, never skipped, are proposal DOD-007, retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Nothing reaches main with a failing required check"
        by: agent
        words: "Yes, when green (Recommended)"
        approved: "2026-11-02, kit session 90a76337, his answer to the agent's question whether CI's checks should become required in the main protection ruleset"
      - part: "Work is done when it builds with zero warnings, warnings from outside any project included"
        by: agent
        words: "Yes, add it (Recommended)"
        approved: "2026-11-04, kit session 90a76337, his answer to the agent's question whether to add -warnaserror to the CI build step"
      - part: "Before a PR is done, each warning, a should rule's finding included, is fixed or labelled as a reasoned exception"
        by: agent
        words: "Fix or label each (Recommended)"
        approved: "2026-11-29, kit session 90a76337, his answer to the agent's question how DOD-001's zero warnings should work with should-rule checks warning"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "owner, 2026-11-02", "owner, 2026-11-04", "owner, 2026-11-29"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ruleset: main protection requires the CI checks to pass before merging: in the kit, the dotnet and kit checks; in an app, the .NET CI's build and secret scan and the app checks (templates/github/main-protection.json)"
    scope: core
    paths: ["**"]
  - id: DOD-003
    statement: "Before a branch's pull request opens, and again after each round of fixes, an independent read-only reviewer agent that hasn't seen the work (.claude/agents/reviewer.md) reviews the branch against docs/code-review.md; the implementing agent answers each finding (DOD-005); reviews end at the first round with nothing blocking or should-fix, or after the third round, when the owner decides each finding still open."
    why: "A reviewer with fresh eyes caught four blocking issues in one project, and reviewing every nit fix again turned PRs 32 and 33 into hours-long loops. When his Copilot credits ran out, the owner asked for a reviewer agent that has never seen the code to take over code review (2026-11-14, ADR-0067), chose the read-only reviewer agent working from docs/code-review.md before each PR opens and after each fix round (2026-11-15), the stopping rule (2026-11-10), and a cap of three rounds, after which he decides (2026-11-29, ADR-0100); answering each finding is his request (DOD-005). The rest moved: reviewing against the rule files too, reviewing a bot's PR before it merges, and ranking findings Blocking, Should fix or Consider are proposal DOD-008, retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "An independent reviewer agent that hasn't seen the work takes over code review"
        by: owner
        words: "I ran out of Copilot credits. You gotta take over code review again"
        said: "2026-11-14, kit session 90a76337"
      - part: "The reviewer agent has never seen the code"
        by: owner
        words: "I told you that I needed you to take over code review like before (with a reviewer agent that has never seen the code before- or however we did this previously)."
        said: "2026-11-14, kit session 90a76337"
      - part: "Read-only (.claude/agents/reviewer.md), it reviews each branch against docs/code-review.md before the pull request opens and after each round of fixes"
        by: agent
        words: "Reviewer agent (Recommended)"
        approved: "2026-11-15, session c20c9462, his answer to the agent's question which review should replace Copilot code review on every kit PR"
      - part: "The implementing agent answers each finding (DOD-005)"
        by: owner
        words: "Address each one and (once you've either fixed or otherwise completed) resolve each conversation with the appropriate resolution status (Addressed, Won't Fix or Incorrect)."
        said: "2026-11-03, kit session 90a76337"
      - part: "Reviews end at the first round with nothing blocking or should-fix"
        by: agent
        words: "Yes, use that rule"
        approved: "2026-11-10, kit session 90a76337, his answer to the agent's proposed stopping rule"
      - part: "Or after the third round, when the owner decides each finding still open"
        by: agent
        words: "Cap at 3, then ask me"
        approved: "2026-11-29, kit session 90a76337, his answer to the agent's question whether to cap reviews at three rounds"
    sources: ["owner, 2026-11-03", "owner, 2026-11-10", "owner, 2026-11-14", "owner, 2026-11-15", "ADR-0067", "owner, 2026-11-29", "ADR-0100"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the reviewer agent exists, read-only and pointed at docs/code-review.md (tools/tests/AgentConfig.Tests.ps1), and Export-KitApp gives every app a copy (tools/tests/Export-KitApp.Tests.ps1); running it and ending the reviews are finish-work steps no tool enforces. Answered findings are DOD-005's"
    scope: core
    paths: ["**"]
  - id: DOD-004
    statement: "A release PR is the owner's: agents never complete or merge one (GIT-003)."
    why: "The owner wants to keep control of releases (2026-11-07 Pacific, 2026-11-08 UTC). Every PR using the PR template with its red-to-green evidence table, and a bot-described PR carrying the evidence comment, are proposal DOD-009. Retired 2026-11-29 (the owner's policy, ADR-0090 decision 17): its parts are GIT-003's, which states the same in his words (CRF-003)."
    layer: owner
    basis: preference
    status: retired
    sources: ["owner, 2026-11-08", "owner, 2026-11-09"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "none: retired; GIT-003 holds it"
    scope: core
    paths: ["**"]
  - id: DOD-005
    statement: "Every review finding on a PR is analyzed and addressed, and its conversation resolved with the right status: Addressed, Won't Fix or Incorrect."
    why: "The owner asked agents to analyze and address each of Copilot's findings and resolve each conversation with its status, on every PR (2026-11-03), and to react to reviews on their own, now and in the future (2026-11-04); the kit applies it to every review. The rest moved: answering each finding with evidence, and won't fix by mode, are proposal DOD-010, retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Every review finding on a PR is analyzed and addressed, and its conversation resolved as Addressed, Won't Fix or Incorrect, on every PR"
        by: owner
        words: "PR 5 has comments made by Copilot (\"Changes recommended\"). Please review them, analyze each of each of Copilot's findings. Address each one and (once you've either fixed or otherwise completed) resolve each conversation with the appropriate resolution status (Addressed, Won't Fix or Incorrect). I'd like you to do this with every PR"
        said: "2026-11-03, kit session 90a76337"
      - part: "Agents do it on their own, now and in the future"
        by: owner
        words: "I expected you to react to those automatically (like you've done before). You didn't. Please do (now and in the future)"
        said: "2026-11-04, kit session 90a76337"
    sources: ["owner, 2026-11-03", "owner, 2026-11-04"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ruleset: main protection requires review conversations resolved before merging (since 2026-11-09)"
      - kind: gate
        in: [app]
        how: "ruleset: every app New-KitApp creates gets the same rule (on GitHub Free, available on public apps; enforcement there not yet verified, ADR-0033)"
    scope: core
    paths: ["**"]
  - id: DOD-006
    statement: "Release PRs are the owner's: agents never complete or merge one (GIT-003)."
    why: "The owner wants to keep control of releases (2026-11-07 Pacific, 2026-11-08 UTC). The evidence comment an agent posts on a PR whose description a bot writes, naming the head commit, is proposal DOD-011. Retired 2026-11-29 (the owner's policy, ADR-0090 decision 17): its parts are GIT-003's, which states the same in his words (CRF-003)."
    layer: owner
    basis: preference
    status: retired
    sources: ["owner, 2026-11-08", "owner, 2026-11-09"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "none: retired; GIT-003 holds it"
    scope: core
    paths: ["**"]
---

# Definition of done

Done means verified, with the evidence shown; reporting done with evidence (DOD-002) and the parts of this list the owner hasn't adopted are proposals, in `docs/proposals/definition-of-done.md`. The `finish-work` skill (`.claude/skills/finish-work/SKILL.md`) walks through this list before a PR is opened.
