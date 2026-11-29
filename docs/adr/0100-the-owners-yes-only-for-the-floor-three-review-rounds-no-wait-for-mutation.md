# ADR-0100: The owner's yes only for the floor, at most three review rounds, and no wait for mutation testing

- **Status:** Accepted
- **Date:** 2026-11-28

## Context

The owner, 2026-11-28: "I feel like the guardrails are the thing that is dragging this development out. Just please make sure we're not adding a bunch of restrictions that are not needed/warranted." An audit measured what each process rule costs, from the PR history:

- **The guardrail-PR yes** (ADR-0035, owner 2026-11-10). A PR that changes any guardrail waits for the owner's yes at its head commit, and a commit pushed after his yes needs a new one. PRs 96, 118, 132, 143 and 146 needed it. Each waited 6 to 40 hours from a clean review to the yes and was open 21 to 67 hours in all; most agent PRs merge in under an hour. PR 146 needed two yeses because a merge from `main` moved its head. The list also catches changes that weaken nothing: PR 118 made gitleaks scan more commits, and PR 96 added an advisory rule to `docs/code-review.md`.
- **Review rounds** (DOD-003, owner 2026-11-09). Reviews end at the first round with nothing blocking or should-fix, with no cap. PR 143 ran more than 11 rounds over 48 hours and 100 commits; PR 152 has run 8.
- **Waiting for every check** (`finish-work` step 4). A merge waits for every run on the head, required or not. Mutation testing takes a median 15 minutes on a PR, against CI's 9 (the last 200 pull request runs), and it isn't required.

On 2026-11-15 the owner had already said, for auto mode: "don't ask for permissions for changing things like guardrail things", and preferred to undo with Git. That never reached the kit's rules.

## Options

### Option 1: Keep the rules

- **Trade-offs:** No change. The delays above continue.
- **Reversibility:** Nothing to undo.
- **Risk:** The owner's time goes on yeses for changes he wouldn't refuse.

### Option 2: Ask only for the floor, cap reviews at three rounds, and wait only for the required checks and the performance run

- **Trade-offs:** The owner's yes covers only a change to the floor: what states or enforces secrets, main's protection, releases, money and cloud, deletions and installs, and the floor's list itself. Every other guardrail change merges in auto mode, with a PR comment that names what changed and its undo (`git revert -m 1 <merge commit>`). His yes holds until a later commit changes the floor again, so a merge from `main` keeps it. After the third review round, the owner decides each blocking or should-fix finding still open. A merge waits for the checks the ruleset requires and the performance run; a red mutation run becomes a fix, in the PR if it's still open or in a follow-up.
- **Reversibility:** Easy: each part is a few sentences in `AGENTS.md`, `finish-work` and three rules.
- **Risk:** Medium-low. A guardrail change outside the floor could merge with a flaw the owner would have caught. Its undo is on the PR, the reviewer still reviews it, and the floor (what can't be undone) still waits for him. A mutation regression could merge and be found by the nightly run, not before.

### Option 3: Drop the guardrail list and the review cap altogether

- **Trade-offs:** The fastest, but the floor would merge without the owner, and the reviews would end wherever the agent chose.
- **Reversibility:** Easy to write back, but a merged change to the floor (a weakened ruleset, a removed secret deny rule) may not be undoable once it's used.
- **Risk:** High.

## Recommendation

Option 2: it keeps the owner's yes where a mistake can't be undone, and gives back the hours the rest cost.

## Decision

Accepted by the owner, 2026-11-28, item by item. Item 7, the yes: "Yes only for the floor (Recommended)". Item 8, review rounds: "Cap at 3, then ask me". Item 9, mutation testing: "Don't wait for it (Recommended)". The cap reverses his 2026-11-09 "no cap on review rounds".

## Consequences

- `AGENTS.md` "Working modes" names the floor and the other guardrails. "Always ask" asks before merging a change to the floor. GIT-003 and SEC-003 say "a change to the floor".
- `finish-work` step 2 runs at most three rounds, then asks the owner to decide what's still open. Step 4 doesn't wait for mutation testing. Step 5 holds a floor change for his yes, and puts every other guardrail change's undo on the PR.
- DOD-003 ends the reviews at a clean round or after the third.
- `tools/tests/AgentConfig.Tests.ps1` pins each of these.
- What gets harder: telling a floor change from another guardrail change is the agent's call. The floor list is in `AGENTS.md` and `finish-work`, and a change to the list itself is a floor change.
- A better design for item 9 waits: `Wait-PullRequest` still waits for every run. A switch to leave out a named workflow would end its wait at the required checks and the performance run. Until then, `finish-work` stops waiting once only runs that aren't required are left.

## Pillars affected

- **Operational excellence:** the owner's time goes where only he can decide; changes he wouldn't refuse merge in hours, not days.
- **Security:** the floor still waits for his yes, in both modes, and every other guardrail change carries its undo.
- **Reliability:** a mutation regression is found by the nightly run or the PR's own run, and fixed in a follow-up, not before the merge.

## Sources

- owner, 2026-11-15 and 2026-11-28
- PR history: `gh pr view` on kit PRs 90 to 155, and `gh run list` on the last 200 pull request runs, 2026-11-28
