# ADR-0100: The owner's yes only for the hard limits, at most three review rounds, and no wait for mutation testing

- **Status:** Accepted
- **Date:** 2026-11-28

## Context

The owner, 2026-11-28: "I feel like the guardrails are the thing that is dragging this development out. Just please make sure we're not adding a bunch of restrictions that are not needed/warranted." An audit measured what each process rule costs, from the PR history:

- **The guardrail-PR yes** (ADR-0035, owner 2026-11-10). A PR that changes any guardrail waits for the owner's yes at its head commit, and a commit pushed after his yes needs a new one. PRs 96, 118, 132, 143 and 146 needed it. Each waited 6 to 40 hours from a clean review to the yes, and four of them were open 21 to 67 hours in all (PR 96, 6 hours); most agent PRs merge in under an hour. The list also catches changes that weaken nothing: PR 118 made gitleaks scan more commits, and PR 96 added an advisory rule to `docs/code-review.md`.
- **Review rounds** (DOD-003, owner 2026-11-09). Reviews end at the first round with nothing blocking or should-fix, with no cap. PR 143 ran 18 rounds over 48 hours and 100 commits; PR 152 has posted 11 round reports.
- **Waiting for every check** (`finish-work` step 4). A merge waits for every run on the head, required or not. Mutation testing isn't required, and it takes far longer: its last 10 successful pull request runs took 49 to 120 minutes (median about 80), against 7 to 13 minutes for CI's last 20 (median about 10), timed from each run's start to its last update (`gh run list --status success`).

On 2026-11-15 the owner had already said, for auto mode: "don't ask for permissions for changing things like guardrail things", and preferred to undo with Git. That never reached the kit's rules.

## Options

### Option 1: Keep the rules

- **Trade-offs:** No change. The delays above continue.
- **Reversibility:** Nothing to undo.
- **Risk:** The owner's time goes on yeses for changes he wouldn't refuse.

### Option 2: Ask only for the hard limits, cap reviews at three rounds, and don't wait for mutation testing

- **Trade-offs:** The owner's yes covers only a change to the hard limits, his "floor". These are secrets, main's protection, releases, money and cloud, deletions, installs and making a repo public, with everything that states or enforces them: the deny rules, the secret scans, the asks for those steps, the command guard and its hook, the tests that prove each step still asks, and the rule that a change to them waits for him. In the kit, a change to `.claude/settings.json` or the guard that only stops a routine command from prompting, with every hard-limit test unchanged or extended and passing, is outside them. An app has no hard-limit tests, so there every change to the settings' asks or the guard is a change to the hard limits. Every other guardrail change merges in auto mode, with a PR comment that names what changed and its undo (`git revert -m 1 <merge commit>`). His yes holds while the PR's own change to the hard limits stays as he saw it. `finish-work` compares `git diff origin/main...HEAD` over their files at his yes and before the merge, so a merge from `main` keeps it unless a conflict changed their text. After the third review round, the owner decides each blocking or should-fix finding still open, and only the fixes he asks for may follow. A merge still waits for every other check and run, required or not (ADR-0062, ADR-0095). A red mutation run becomes a fix, in the PR if it's still open or in a follow-up.
- **Reversibility:** Easy: each part is a few sentences in `AGENTS.md`, `finish-work` and three rules.
- **Risk:** Medium-low. A guardrail change outside the hard limits could merge with a flaw the owner would have caught. Its undo is on the PR, the reviewer still reviews it, and the hard limits, which can't be undone, still wait for him. A mutation regression could merge and be found by the nightly run, not before.

### Option 3: Drop the guardrail list and the review cap altogether

- **Trade-offs:** The fastest, but a change to the hard limits would merge without the owner, and the reviews would end wherever the agent chose.
- **Reversibility:** Easy to write back, but a merged change to the hard limits (a weakened ruleset, a removed secret deny rule) may not be undoable once it's used.
- **Risk:** High.

## Recommendation

Option 2: it keeps the owner's yes where a mistake can't be undone, and gives back the hours the rest cost.

## Decision

Accepted by the owner, 2026-11-28, item by item. Item 7, the yes: "Yes only for the floor (Recommended)". Item 8, review rounds: "Cap at 3, then ask me". Item 9, mutation testing: "Don't wait for it (Recommended)". Asked after review round 1 whether the asks for making a repo public belong in the hard limits, since going public can't be undone, he answered "Yes, add it (Recommended)". The cap reverses his 2026-11-09 "no cap on review rounds".

## Consequences

- The kit calls the owner's "floor" **the hard limits**. "Whose rules win" already names its top layer Floor: legal, safety, security, privacy and license compliance, "never overridden". The owner's floor is what an agent may change only with his yes, so one word for both would contradict itself. (Update, 2026-11-29: "Whose rules win" has no floor layer any more, ADR-0090 decision 16; the hard limits keep their name.)
- `AGENTS.md` "Working modes" names the hard limits and the other guardrails. "Always ask" asks before merging a change to the hard limits, and before removing or weakening a required CI check or a secret scan. A check that isn't required and scans no secrets is another guardrail. GIT-003 and SEC-003 say the same.
- `finish-work` step 2 runs at most three rounds, then asks the owner to decide what's still open. Step 4 doesn't wait for mutation testing. Step 5 accepts `UNSTABLE` when only mutation runs are failing or pending. It holds a change to the hard limits for his yes, with the comparison above, and puts every other guardrail change's undo on the PR.
- DOD-003 ends the reviews at a clean round or after the third.
- `tools/tests/AgentConfig.Tests.ps1` pins each of these. `tools/tests/RuleDrift.Tests.ps1` checks that both copies of the hard limits name every part. The kit's sync PR tells an app's agent the same (`Sync-KitApp.ps1`).
- What gets harder: telling a change to the hard limits from another guardrail change is the agent's call, where a file holds both. In the kit, the hard-limit tests decide it for the settings and the guard; in an app, every change to them waits for the owner. A change to the list itself, or to the rule that it waits for him, is a change to the hard limits.
- A better design for item 9 waits: `Wait-PullRequest` still waits for every run. A switch to leave out a named workflow would end its wait without mutation testing. Until then, `finish-work` stops waiting once only mutation testing is left. The switch is planned as a follow-up session, proposed with this PR.
- The ADR-0101 PR, which narrows the ask rules, was built under the rule before this one. It changes the asks for releases and `gh api` writes and only extends the hard-limit tests, so this ADR's exemption would put it outside the hard limits. It waits for his yes all the same, because it doesn't merge until this ADR does.
- "Hard limits" meant the "Always ask" steps in ADR-0035 and in `Set-AgentMode.ps1`'s summary. The script now says "Always ask", and ADR-0035's amendment notes the term's new meaning.
- **Amended by ADR-0102 (2026-11-30):** the owner removed the command guard and every permission rule, so the hard limits no longer name the deny rules, the asks in `.claude/settings.json`, the guard or the tests that proved each step still asked, and the exemption for a settings or guard change that only stops a routine prompt is gone. A change to `.claude/settings.json` is another guardrail.

## Pillars affected

- **Operational excellence:** the owner's time goes where only he can decide; changes he wouldn't refuse merge in hours, not days.
- **Security:** the hard limits still wait for his yes, in both modes, and every other guardrail change carries its undo.
- **Reliability:** a mutation regression is found by the nightly run or the PR's own run, and fixed in a follow-up, not before the merge.

## Sources

- owner, 2026-11-15 and 2026-11-28
- PR history: `gh pr view` on kit PRs 90 to 155, and `gh run list --event pull_request --status success` on the last 10 mutation runs and the last 20 CI runs, 2026-11-28
