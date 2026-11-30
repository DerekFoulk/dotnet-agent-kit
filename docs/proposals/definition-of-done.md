---
topic: definition-of-done
proposals:
  - id: DOD-002
    statement: "Report done only with evidence (commands run, counts, links), and state \"not verified\" wherever something wasn't."
    why: "Done was reported before it was verified at least three times. An agent wrote this into the brief's workflow (section 6.3 step 5); the owner approved it only with the brief and PR 2, and his related words are one-off questions that state no rule, so under his policy (2026-11-29, ADR-0090 decision 17) it's a proposal until he adopts or drops it."
    strength: must
    origin:
      - part: "Report done only with evidence (commands run, counts, links)"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3 step 5, commit 091c16e0)"
      - part: "State \"not verified\" wherever something wasn't"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3, commit 091c16e0)"
  - id: DOD-007
    statement: "Before a pull request is done, every CI gate passes, beyond the checks the ruleset requires, and docs and ADRs are updated in the same PR; a failed test of a should rule, which has no reasoned-exception label, is fixed, never skipped to hide it (ADR-0090 decision 13)."
    why: "Agents' additions to the definition of done the owner chose (DOD-001): the brief's every CI gate and docs in the same PR, accepted only in a blanket answer (2026-11-09), and never skipping a failed should-rule test, which his answer that such tests warn didn't present; so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them."
    strength: must
    sources: ["ADR-0090"]
    origin:
      - part: "Every CI gate passes, beyond the checks the ruleset requires"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3 step 5, commit 091c16e0)"
      - part: "Docs and ADRs are updated in the same PR"
        by: agent
        proposed: "2026-11-01, the kit brief (commit 091c16e0)"
      - part: "A failed test of a should rule is fixed, never skipped to hide it"
        by: agent
        proposed: "2026-11-28, commit bd34e32a"
  - id: DOD-008
    statement: "The reviewer agent (DOD-003) reviews against the kit's rule files too, reviews a PR a bot opens before it merges, and ranks each finding Blocking, Should fix or Consider."
    why: "Agents' additions to the review the owner chose (DOD-003): his pick named review against docs/code-review.md before a PR opens, and the stopping rule he chose names blocking and should-fix findings, but the rule files, a bot's PR and the three ranks were approved only with pull requests, so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them."
    strength: should
    sources: ["ADR-0067"]
    origin:
      - part: "Reviews against the kit's rule files too"
        by: agent
        proposed: "2026-11-12, kit session 90a76337"
      - part: "A PR a bot opens is reviewed before it merges"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef (DOD-006)"
      - part: "The reviewer ranks each finding Blocking, Should fix or Consider"
        by: agent
        proposed: "2026-11-14, commit 61eda5fb (PR 75)"
  - id: DOD-009
    statement: "Every PR uses the PR template (.github/pull_request_template.md), including the red-to-green evidence table; a PR whose description a bot writes carries the evidence as DOD-011 says."
    why: "An agent designed the template's evidence table so the owner can review TDD evidence without digging through commits; he approved it only with PR 2 and a blanket answer, so under his policy (2026-11-29, ADR-0090 decision 17) it's a proposal until he adopts or drops it. His own words, that a release PR is his, are DOD-004's."
    strength: should
    origin:
      - part: "Every PR uses the PR template, including the red-to-green evidence table"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3 step 7, commit 091c16e0)"
      - part: "A PR whose description a bot writes carries the evidence as DOD-011 says"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef (DOD-006)"
  - id: DOD-010
    statement: "Every review finding on a PR is answered with evidence, and one left unfixed is resolved as won't fix only with the owner's OK in review mode, or with the agent's reason in the reply in auto mode."
    why: "Agents' additions to the review answers the owner asked for (DOD-005): the evidence (ADR-0028) and won't fix split by working mode (ADR-0035) were approved only with PRs 6 and 19, so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them. tools/KitReview.psm1 still refuses won't fix without -OwnerApproved."
    strength: must
    sources: ["ADR-0028", "ADR-0035"]
    origin:
      - part: "Each finding is answered with evidence"
        by: agent
        proposed: "2026-11-03, commit b8a3aaf3 (ADR-0028)"
      - part: "Won't fix by mode: in review mode only with the owner's OK, in auto mode with the agent's reason in the reply"
        by: agent
        proposed: "2026-11-08, PR 19 (ADR-0035)"
  - id: DOD-011
    statement: "A PR whose description a bot writes, such as Dependabot's, keeps that description. In either mode, before the PR is merged, the agent handling it posts the template's sections as a PR comment: 'What and why'; 'Red → green evidence' for any behavior change an agent added, one row per test-list item (a bot's own commits need none); 'Checks run', with code review's findings and how each was answered; 'For the owner'; and 'Not verified'. The comment names the head commit its counts come from, which must be the commit the PR is merged at: when the head moves, as it does when a lock-file refresh pushes or Dependabot rebases, the agent posts a new one. That comment stands in for the complete description a merge needs, whoever merges the PR."
    why: "Dependabot writes its own description, so the PR template can't apply to its PRs, yet the owner still needs the evidence; PRs 25 and 26 were merged with the evidence in a PR comment instead. The owner's \"Option C it is.\" picked the Dependabot merge policy, and this comment was accepted only in a blanket answer (2026-11-09), so under his policy (2026-11-29, ADR-0090 decision 17) it's a proposal until he adopts or drops it. His own words, that release PRs are his, are DOD-006's."
    strength: must
    sources: ["ADR-0035", "ADR-0041"]
    origin:
      - part: "Before a bot-described PR is merged, the agent handling it posts the evidence the template asks for as a PR comment"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef"
      - part: "It keeps its description, and the comment lists 'What and why', 'Red → green evidence', 'Checks run', 'For the owner' and 'Not verified'"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef (the template's headings by name from commit 124ae525, 2026-11-09)"
      - part: "The comment names the head commit its counts come from, the commit the PR is merged at, and a new one is posted when the head moves"
        by: agent
        proposed: "2026-11-08, commit 9e9a6a97"
      - part: "The comment stands in for the complete description a merge needs, whoever merges the PR"
        by: agent
        proposed: "2026-11-08, commit 00fc2008"
---

# Definition of done proposals

Agents' proposals for `docs/standards/definition-of-done.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
