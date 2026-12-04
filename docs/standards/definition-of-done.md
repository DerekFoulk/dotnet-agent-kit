---
topic: definition-of-done
rules:
  - id: DOD-001
    statement: "Before a pull request is done, every build warning, including a should rule's finding that CI shows as a warning, is fixed or labelled where it lives as a reasoned exception, and nothing reaches main with a failing required check."
    why: "A shared, checkable meaning of done stops premature done reports. The owner chose that the main protection ruleset require CI's checks once they ran green (2026-11-02), that warnings from outside any project fail CI too (2026-11-04), and that before a PR is done an agent fixes or labels each warning (2026-11-29); on 2026-11-30 he made it a kit default, a must. The rest moved: every CI gate beyond the required checks, and docs and ADRs in the same PR are DOD-007, and a failed should-rule test fixed, never skipped, is agent rule DOD-012 (both proposals until the owner adopted them on 2026-11-30, ADR-0103), retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17)."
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
    statement: "Before a branch's pull request opens, and again after each round of fixes, an independent read-only reviewer agent that hasn't seen the work (.claude/agents/reviewer.md) reviews the branch against docs/code-review.md; the implementing agent answers each finding (DOD-005); reviews end at the first round with nothing blocking or should-fix, or after the third round, when the developer decides each finding still open."
    why: "A reviewer with fresh eyes caught four blocking issues in one project, and reviewing every nit fix again turned PRs 32 and 33 into hours-long loops. When his Copilot credits ran out, the owner asked for a reviewer agent that has never seen the code to take over code review (2026-11-14, ADR-0067), chose the read-only reviewer agent working from docs/code-review.md before each PR opens and after each fix round (2026-11-15), the stopping rule (2026-11-10), and a cap of three rounds, after which he decides (2026-11-29, ADR-0100); answering each finding is his request (DOD-005). The rest moved: reviewing against the rule files too, reviewing a bot's PR before it merges, and ranking findings Blocking, Should fix or Consider are DOD-008 (a proposal until the owner adopted it on 2026-11-30, ADR-0103), retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17)."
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
        how: "the reviewer agent exists, read-only and pointed at docs/code-review.md (tools/tests/AgentConfig.Tests.ps1), and Export-KitApp gives every app a copy (tools/tests/Export-KitApp.Tests.ps1); running it and ending the reviews are finish-work steps no tool enforces. Answered findings are DOD-005's and DOD-010's"
    scope: core
    paths: ["**"]
  - id: DOD-004
    statement: "A release PR is the owner's: agents never complete or merge one (GIT-003)."
    why: "The owner wants to keep control of releases (2026-11-07 Pacific, 2026-11-08 UTC). Every PR using the PR template with its red-to-green evidence table, and a bot-described PR carrying the evidence comment, are DOD-009 (a proposal until the owner adopted it on 2026-11-30, ADR-0103). Retired 2026-11-29 (the owner's policy, ADR-0090 decision 17): its parts are GIT-003's, which states the same in his words (CRF-003)."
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
  - id: DOD-006
    statement: "Release PRs are the owner's: agents never complete or merge one (GIT-003)."
    why: "The owner wants to keep control of releases (2026-11-07 Pacific, 2026-11-08 UTC). The evidence comment an agent posts on a PR whose description a bot writes, naming the head commit, is DOD-011 (a proposal until the owner adopted it on 2026-11-30, ADR-0103). Retired 2026-11-29 (the owner's policy, ADR-0090 decision 17): its parts are GIT-003's, which states the same in his words (CRF-003)."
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
  - id: DOD-007
    statement: "Before a pull request is done, every CI gate passes, beyond the checks the ruleset requires, and docs and ADRs are updated in the same PR."
    why: "Agents' additions to the definition of done the owner chose (DOD-001): the brief's every CI gate and docs in the same PR, accepted only in a blanket answer (2026-11-09), and never skipping a failed should-rule test, which his answer that such tests warn didn't present; under his policy (2026-11-29, ADR-0090 decision 17) they were a proposal until the owner adopted the first two as this kit default in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103). Never skipping a failed should-rule test to hide it is agent rule DOD-012."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Every CI gate passes, beyond the checks the ruleset requires"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3 step 5, commit 091c16e0)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "Docs and ADRs are updated in the same PR"
        by: agent
        proposed: "2026-11-01, the kit brief (commit 091c16e0)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0090", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the checks beyond the ruleset's required ones have no gate of their own (DOD-001's ruleset holds the required ones): finish-work step 5 waits for every check and run, required or not, and code review checks that docs and ADRs change in the same PR"
    scope: core
    paths: ["**"]
  - id: DOD-008
    statement: "The reviewer agent (DOD-003) reviews against the kit's rule files too, reviews a PR a bot opens before it merges, and ranks each finding Blocking, Should fix or Consider."
    why: "Agents' additions to the review the owner chose (DOD-003): his pick named review against docs/code-review.md before a PR opens, and the stopping rule he chose names blocking and should-fix findings, but the rule files, a bot's PR and the three ranks were approved only with pull requests, so under his policy (2026-11-29, ADR-0090 decision 17) they were a proposal until the owner adopted them as a kit default in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    origin:
      - part: "Reviews against the kit's rule files too"
        by: agent
        proposed: "2026-11-12, kit session 90a76337"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "A PR a bot opens is reviewed before it merges"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef (DOD-006)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "The reviewer ranks each finding Blocking, Should fix or Consider"
        by: agent
        proposed: "2026-11-14, commit 61eda5fb (PR 75)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0067", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the reviewer agent (.claude/agents/reviewer.md) reviews against docs/code-review.md and the rule files, and ranks each finding; finish-work step 2 runs it, and step 5 merges a PR, a bot's included, only once the latest reviewer round is on its head commit"
    scope: core
    paths: ["**"]
  - id: DOD-009
    statement: "Every PR uses the PR template (.github/pull_request_template.md), including the red-to-green evidence table; a PR whose description a bot writes carries the evidence as DOD-011 says."
    why: "An agent designed the template's evidence table so the owner can review TDD evidence without digging through commits; he approved it only with PR 2 and a blanket answer. His own words, that a release PR is his, are DOD-004's. The owner adopted it as a kit default in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    origin:
      - part: "Every PR uses the PR template, including the red-to-green evidence table"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3 step 7, commit 091c16e0)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "A PR whose description a bot writes carries the evidence as DOD-011 says"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef (DOD-006)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "finish-work step 4 opens the PR from .github/pull_request_template.md; code review checks the evidence table"
    scope: core
    paths: ["**"]
---

# Definition of done

Done means verified, with the evidence shown; reporting done with evidence (DOD-002), answering each finding (DOD-005, DOD-010), a bot's PR comment (DOD-011) and never hiding a should rule's failed test (DOD-012) are agent rules, in `docs/standards/agent-rules.md` (ADR-0103). The `finish-work` skill (`.claude/skills/finish-work/SKILL.md`) walks through this list before a PR is opened.
