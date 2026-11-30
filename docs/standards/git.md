---
topic: git
rules:
  - id: GIT-001
    statement: "Pull requests merge into main with a merge commit; squash and rebase merges are disabled."
    why: "Keeps each red and green commit and the PR boundary in history; an agent-chosen rebase merge once forced three history rewrites."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Merge commits only (no fast-forward), and no squashing"
        by: owner
        words: "I have used GitFlow with no fast-forward and no squashing in pretty much all of my projects since I discovered GitFlow."
        said: "2026-10-26, claude.ai 'Automated stock trading software plan'"
      - part: "Rebase merges disabled"
        by: owner
        words: "I am not a huge fan of the rebase and merge"
        said: "2026-10-26, StarCitizenCcuTool session 7d44c7a2"
    sources: ["owner, 2026-10-26", "ADR-0007"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ruleset: main protection allows merge commits only (pull_request rule, allowed_merge_methods merge)"
    scope: core
    paths: ["**"]
  - id: GIT-002
    statement: "Work on short-lived branches from main (GitHub Flow); every change reaches main through a pull request, never a direct push."
    why: "An agent recommended GitHub Flow, which fits continuously delivered software, and the owner accepted it in place of the GitFlow he had asked for; the pull-request-only clause is an agent's, which he approved with PR 65."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Work on short-lived branches from main (GitHub Flow)"
        by: agent
        approved: "2026-10-25, StarCitizenCcuTool session 7d44c7a2"
        words: "2) GitHub Flow is fine"
      - part: "Every change reaches main through a pull request, never a direct push"
        by: agent
        approved: "2026-11-13, PR 65"
    sources: ["owner, 2026-10-26", "ADR-0007"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ruleset: main protection requires a pull request"
    scope: core
    paths: ["**"]
  - id: GIT-003
    statement: "Nobody force-pushes main or deletes it (GIT-002 keeps direct pushes out); agents merge a PR only as the working mode allows (in review mode, when the owner says so for that PR), never a release PR, and a change to the hard limits only on the owner's yes for that PR, which holds while the PR's own change to them stays as he saw it."
    why: "Branch protection was approved in one project; the owner then chose auto mode by default, where the agent merges its own PRs once they're green and reviewed, and kept releases his (ADR-0035). An agent's ADR-0100, which he approved with PR 160, narrowed his yes to the hard limits (secrets, main's protection, releases, money and cloud, deletions, installs, making a repo public, what enforces them, and this rule): every other guardrail change merges in auto mode with its undo on the PR (ADR-0100)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Nobody force-pushes main or deletes it"
        by: agent
        approved: "2026-11-09, kit session 90a76337"
        words: "For everything except the 3 replies here, I accept your recommendations"
      - part: "Agents merge PRs by working mode: in auto mode, the agent merges its own"
        by: owner
        words: "Can default to a mode where you just keep doing what needs to be done- so I don't have to approve things and I don't have to merge PRs- you do it all?"
        said: "2026-11-08, kit session 90a76337"
      - part: "In review mode, an agent merges only when the owner says so for that PR"
        by: agent
        approved: "2026-11-09, kit session 90a76337"
        words: "For everything except the 3 replies here, I accept your recommendations"
      - part: "Never a release PR"
        by: owner
        words: "I do wish for you to not automatically complete/merge release PRs. I wish to maintain control of releases."
        said: "2026-11-08, kit session 90a76337"
      - part: "A guardrail change merges only on the owner's yes for that PR"
        by: agent
        approved: "2026-11-10, kit session 90a76337"
        words: "Sounds good. Do so."
      - part: "Guardrail changes need no yes from him in auto mode"
        by: owner
        words: "Yeah- don't ask for permissions for changing things like guardrail things and/or the permission prompts from '.claude/settings.json'."
        said: "2026-11-15, kit session 90a76337"
      - part: "His yes is kept for the hard limits only, and holds while the PR's own change to them stays as he saw it"
        by: agent
        approved: "2026-11-28, kit session 90a76337, ADR-0100's item 7 (merged in PR 160 on 2026-11-29)"
    sources: ["ADR-0007", "ADR-0010", "ADR-0035", "owner, 2026-11-09", "owner, 2026-11-10", "owner, 2026-11-28", "ADR-0100", "owner, 2026-11-08", "owner, 2026-11-15"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ruleset: main protection blocks force-pushes and deletion"
      - kind: advisory
        in: [kit, app]
        how: "merging by mode, backed in review mode by the gh pr merge ask rule Set-AgentMode.ps1 adds to .claude/settings.local.json"
    scope: core
    paths: ["**"]
  - id: GIT-004
    statement: "Commit subjects and PR titles are Conventional Commits, with type feat, fix, docs, style, refactor, perf, test, build, ci, chore or revert; ! or BREAKING CHANGE marks a major change. git revert's own 'Revert \"<subject>\"' form is accepted when the reverted subject is."
    why: "Commit types drive automatic versions (ADR-0019), and the merge commit message is the PR title (ADR-0022)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Commit subjects and PR titles are Conventional Commits, with a type prefix and ! or BREAKING CHANGE for a major change"
        by: agent
        approved: "2026-11-02, PR 2"
      - part: "The closed type list (feat, fix, docs, style, refactor, perf, test, build, ci, chore, revert) and git revert's 'Revert \"<subject>\"' form"
        by: agent
        approved: "2026-11-04, PR 5"
    sources: ["ADR-0006", "ADR-0022", "ADR-0027"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: pr-title.yml checks the PR title, re-run when it's edited; kit-checks.reusable.yml checks every commit subject"
      - kind: gate
        in: [app]
        how: "ci: app-checks.reusable.yml checks the PR title and every commit subject"
      - kind: advisory
        in: [kit, app]
        how: "early feedback, not a gate: the commit-msg hook (.githooks, ADR-0027) applies the same rule before each commit; CI is the gate"
    scope: core
    paths: ["**"]
  - id: GIT-005
    statement: "A test-first commit carries the trailer 'TDD: red' and the commit that makes it pass carries 'TDD: green', in the message's final paragraph."
    why: "Makes the red-then-green order visible and checkable in history."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Test first: a failing (red) test, then the code that makes it pass (green)"
        by: owner
        words: "They fail initially, then I write the code under test until the tests turn green (pass)."
        said: "2026-10-26, claude.ai 'Automated stock trading software plan'"
      - part: "Mark the red and green commits with the trailer 'TDD: red' or 'TDD: green', so their order is checkable in history"
        by: agent
        approved: "2026-11-02, kit session 90a76337, choosing the agent's recommended trailer"
      - part: "The trailer goes in the message's final paragraph"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-11-01", "ADR-0006", "owner, 2026-10-26"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: kit-checks.reusable.yml runs tools/Test-RedGreenOrder.ps1 on the branch's own commits in every pull request; commits made after 2026-11-02 count only with a real trailer"
      - kind: gate
        in: [app]
        how: "ci: app-checks.reusable.yml runs tools/Test-RedGreenOrder.ps1 the same way"
    scope: core
    paths: ["**"]
---

# Git

GitHub Flow with merge commits only (ADR-0007). History should tell the story as it happened, so every red and green commit stays visible.

## Commit message shape

```text
test: reject empty bookmark titles

TDD: red
Co-Authored-By: ...
```

Trailers must share the final paragraph. Git reads only the last paragraph as trailers, so a `TDD:` line in its own paragraph followed by `Co-Authored-By:` isn't one (ADR-0006). The red→green check also accepts the line anywhere in the body, so build steps 1 and 2 still count.
