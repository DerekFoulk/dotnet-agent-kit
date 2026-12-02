---
topic: git
rules:
  - id: GIT-001
    statement: "Pull requests merge into main with a merge commit (no fast-forward); squash and rebase merges are disabled."
    why: "The owner's own practice: merge commits with no fast-forward and no squashing, and no rebase merges, so history tells the story as it happened and keeps each red and green commit and the PR boundary; an agent-chosen rebase merge once forced three history rewrites. It stays a must while he checks it (2026-11-29)."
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
        words: "I have always used GitFlow with no fast-forward merges. I am not a huge fan of the rebase and merge"
        said: "2026-10-26, StarCitizenCcuTool session 7d44c7a2"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "owner, 2026-10-26", "owner, 2026-11-29", "ADR-0007"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ruleset: main protection allows merge commits only (pull_request rule, allowed_merge_methods merge)"
    scope: core
    paths: ["**"]
  - id: GIT-002
    statement: "Work in GitHub Flow: each change on a short-lived branch from main, merged into main through a pull request, never pushed to main directly."
    why: "An agent recommended GitHub Flow, which fits continuously delivered software, and the owner chose it in place of the GitFlow he had used (\"2) GitHub Flow is fine\"); he then asked for main to require a pull request. It stays a must while he checks it (2026-11-29)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Work on short-lived branches from main (GitHub Flow)"
        by: agent
        words: "2) GitHub Flow is fine"
        approved: "2026-10-25, StarCitizenCcuTool session 7d44c7a2"
      - part: "Every change reaches main through a pull request, never a direct push"
        by: agent
        words: "Yes: protect main (PR required, the four checks required, linear history) and take PR #2 out of draft."
        approved: "2026-10-26, StarCitizenCcuTool session 7d44c7a2"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "owner, 2026-10-25", "owner, 2026-10-26", "owner, 2026-11-29", "ADR-0007"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ruleset: main protection requires a pull request"
    scope: core
    paths: ["**"]
  - id: GIT-003
    statement: "Agents merge a PR only as the working mode allows: in auto mode an agent merges its own once it is ready; in review mode, only when the owner says so for that PR. Agents never merge a release PR, and a change to the hard limits merges only on the owner's yes for that PR."
    why: "The owner asked for auto mode by default, where the agent merges its own PRs, with an easy way back to review mode, and kept releases his (ADR-0035); he then chose to keep his yes only for changes to the hard limits (\"Yes only for the floor (Recommended)\", 2026-11-29), and to count the asks before making a repo public among them (\"Yes, add it (Recommended)\"). That nobody force-pushes or deletes main is GIT-006, which he adopted on 2026-11-30, and that his yes holds while the PR's own change to the hard limits stays as he saw it (ADR-0100) is proposal GIT-008, both moved out of this rule on 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Agents merge PRs by working mode: in auto mode, the agent merges its own"
        by: owner
        words: "Can default to a mode where you just keep doing what needs to be done- so I don't have to approve things and I don't have to merge PRs- you do it all?"
        said: "2026-11-08, kit session 90a76337"
      - part: "In review mode, an agent merges only when the owner says so for that PR"
        by: owner
        words: "Make it easy for me to switch back to whatever \"mode\" you want to call what we've been doing recently"
        said: "2026-11-08, kit session 90a76337"
      - part: "Never a release PR"
        by: owner
        words: "I do wish for you to not automatically complete/merge release PRs. I wish to maintain control of releases."
        said: "2026-11-08, kit session 90a76337"
      - part: "Agents never merge the release PR"
        by: owner
        words: "DO NOT MERGE THE RELEASE PR"
        said: "2026-11-09, kit session 90a76337"
      - part: "A change to the hard limits merges only on the owner's yes for that PR"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337"
    sources: ["owner, 2026-11-08", "owner, 2026-11-09", "owner, 2026-11-29", "ADR-0007", "ADR-0010", "ADR-0035", "ADR-0100"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "merging by mode, backed in review mode by the gh pr merge ask rule Set-AgentMode.ps1 adds to .claude/settings.local.json; finish-work step 5 checks that a PR isn't a release PR (its branch doesn't start with release-please--) before any merge, and no CI check stops an agent's merge. The main protection ruleset, which blocks force-pushes and deletion of main (GIT-006), stays as configuration under the hard limits"
    scope: core
    paths: ["**"]
  - id: GIT-004
    statement: "Commit subjects and PR titles are Conventional Commits, with type feat, fix, docs, style, refactor, perf, test, build, ci, chore or revert; ! or BREAKING CHANGE marks a major change. git revert's own 'Revert \"<subject>\"' form is accepted when the reverted subject is."
    why: "Commit types drive automatic versions (ADR-0019), and the merge commit message is the PR title (ADR-0022). Agents wrote the rule; the owner adopted it as his own on 2026-11-29."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Commit subjects and PR titles are Conventional Commits, with the closed type list, ! or BREAKING CHANGE for a major change, and git revert's 'Revert \"<subject>\"' form"
        by: agent
        words: "Yes, adopt it as mine"
        approved: "2026-11-29, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-29", "ADR-0006", "ADR-0022", "ADR-0027"]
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
    statement: "A test-first (red) commit carries the trailer 'TDD: red', and the commit that makes it pass carries 'TDD: green'."
    why: "Makes the red-then-green order of the owner's own test-first practice visible and checkable in history; he picked the trailer from an agent's options. Where the trailer goes in the message moved to proposal GIT-007, retired 2026-11-29 by his policy (ADR-0090 decision 17). It stays a must while he checks it (2026-11-29)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Test first: a failing (red) test, then the code that makes it pass (green)"
        by: owner
        words: "They fail initially, then I write the code under test until the tests turn green (pass)."
        said: "2026-10-26, claude.ai 'Automated stock trading software plan'"
      - part: "Mark the red and green commits with the trailer 'TDD: red' or 'TDD: green'"
        by: agent
        words: "Trailer: TDD: red (Recommended)"
        approved: "2026-11-02, kit session 90a76337"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "owner, 2026-10-26", "owner, 2026-11-02", "owner, 2026-11-29", "ADR-0006"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: kit-checks.reusable.yml runs tools/Test-RedGreenOrder.ps1 on the branch's own commits in every pull request; commits made after 2026-11-02 count only with a real trailer"
      - kind: gate
        in: [app]
        how: "ci: app-checks.reusable.yml runs tools/Test-RedGreenOrder.ps1 the same way"
    scope: core
    paths: ["**"]
  - id: GIT-006
    statement: "Nobody force-pushes main or deletes it."
    why: "History on main is what every clone and release builds on; a force-push or a deletion loses or rewrites it for everyone. Agents wrote this part of GIT-003 (an earlier project's ADR and the kit's brief, section 6.6, which ADR-0026's ruleset carries out); the owner adopted it on 2026-11-30 (\"This needs to be adopted\"), and it has no onboarding card: the new-app intake never asks about it (ADR-0102's build will record that on the rule). It's one of the hard limits (main's protection)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Nobody force-pushes main or deletes it"
        by: agent
        words: "This needs to be adopted. No card needed, I think."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "ADR-0026"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ruleset: main protection blocks force-pushes and deletion of main, in the kit and in every app New-KitApp makes; changing it is an ask (AGENTS.md, 'Always ask')"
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

Put the trailer in the final paragraph (proposal GIT-007, `docs/proposals/git.md`): git reads only the last paragraph as trailers, so a `TDD:` line in its own paragraph followed by `Co-Authored-By:` isn't one (ADR-0006). The red→green check also accepts the line anywhere in the body, so build steps 1 and 2 still count.
