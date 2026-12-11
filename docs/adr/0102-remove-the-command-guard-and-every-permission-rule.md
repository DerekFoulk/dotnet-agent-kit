# ADR-0102: Remove the command guard and every permission rule

- **Status:** Accepted
- **Date:** 2026-11-30

## Context

`.claude/settings.json` held allow, ask and deny rules (ADR-0026, ADR-0075, ADR-0101), and a PreToolUse hook, the command guard, which applied the ask rules to each Bash or PowerShell command as its shell resolves it (ADR-0077). The aim was a prompt only before the hard limits' steps, such as deleting, force-pushing, releases and installs, and none for routine work.

It didn't get there. Each change to the rules or the guard brought new routine prompts or new holes:

- ADR-0101 counted 81 prompts in 7,409 permission decisions from 2026-11-20 to 11-28, 63 of them routine commands caught by an ask rule.
- PR 170 tried to cut the guard's routine asks. Its review rounds, seven and more, kept finding holes: a spelling, a wrapper or a variable that let a hard-limit step through, or a routine command the change made prompt. It was closed unmerged.

The owner decided on 2026-11-30, first for the guard ("Yes. I'm over it. Remove the guard."), then for every rule: "Just get rid of all of them, please- the allow, ask and deny... It's taken way too long to do and has not produced the results I want." And: "we can test that later and add the 'allows' as needed. I'm done messing with this." His own commit on PR 172 replaced `.claude/settings.json` with only its `$schema`.

What still protects without the rules:

- GitHub's rulesets, which have no bypass: "main protection" rejects direct pushes to `main`, force-pushes and deleting it, and needs the required checks; "release tags" rejects moving or deleting a `v*` tag (ADR-0026, ADR-0097).
- AGENTS.md's "Always ask" list, which agents follow in both modes, and the rule that release PRs are the owner's.
- The secret scans: CI's gitleaks check and `.github/workflows/secret-scan.yml` on every branch and tag push (ADR-0024), and GitHub's push protection.

## Options

### Option 1: Keep the guard and the rules

- **Trade-offs:** Keeps a Claude Code prompt before the common forms of the hard limits' steps, and the deny rules on reading secret files. Keeps the routine prompts too, and the work of closing each hole a review finds, which PR 170 showed doesn't end.
- **Reversibility:** Nothing to undo.
- **Risk:** High for the owner's time: every rule change needs another round of probing. Rules match text and aren't a security boundary (ADR-0075), so the protection was never complete.

### Option 2: Keep only a few asks

The owner first considered keeping asks for `gh repo delete`, `git reset --hard` and `git clean`, and removing the rest.

- **Trade-offs:** Fewer rules to keep, and a prompt before three destructive commands. But each ask is still text matching, with the same holes (a quoted spelling, a wrapper, a variable), and without the guard those holes are wider than before. It keeps a little of the work for a little of the protection.
- **Reversibility:** Easy: add or remove a rule.
- **Risk:** Medium: a prompt that looks like protection but misses other spellings.

### Option 3: Remove the guard and every rule (chosen)

- **Trade-offs:** No permission prompts from the kit's settings, and nothing more to maintain there. Claude Code's own permission modes decide what prompts. Lost: the 11 deny rules on reading secret files (`.env` files; `.pfx`, `.pem`, `.key` and `.snk` files; `~/.ssh`; .NET user secrets), and the prompts before destructive commands (deleting a repo or branch, force-pushing, `git reset --hard`, `git clean`, releases, installs, switching the mode). These rest on "Always ask", the rulesets and the secret scans.
- **Reversibility:** Easy: rules can be added back to `.claude/settings.json`, and the guard's code is in git history.
- **Risk:** Medium: an agent that ignores "Always ask" meets no prompt. The rulesets still stop the irreversible steps on `main` and on release tags, and the secret scans catch a pushed secret.

## Recommendation

Option 3: the owner's decision, and the rules cost more than they protected.

## Decision

Option 3, by the owner on 2026-11-30: "Just get rid of all of them, please- the allow, ask and deny... It's taken way too long to do and has not produced the results I want." Allows are added back as needed, after testing.

## Consequences

- `.claude/settings.json` holds only its `$schema`: no allow, ask or deny rules, no hooks, and no `"disableAllHooks": false`, so a user's own settings can turn hooks off again. An app gets the same through `Export-KitApp.ps1`, which still drops any allow or ask rule for a kit-only script if rules come back.
- Deleted: `tools/KitCommandGuard.psm1`, `tools/Invoke-CommandGuard.ps1` and `tools/tests/KitCommandGuard.Tests.ps1`, and the tests in `tools/tests/AgentConfig.Tests.ps1` of the removed rules and hook. Apps no longer get the guard under `.kit/tools`.
- `Set-AgentMode.ps1` is unchanged: review mode still writes its ask rules into the owner's own `.claude/settings.local.json`.
- AGENTS.md's hard limits no longer name the deny rules, the asks in `.claude/settings.json`, the command guard or their tests; the asks they protected are "Always ask"'s. A change to `.claude/settings.json` is an other guardrail, merged in auto mode with its undo on the PR.
- SEC-002's and SEC-003's enforcement no longer cite Claude Code rules: SEC-002 rests on the agent instructions and the secret scans, and SEC-003 on "Always ask" and the rulesets.
- GAP-044 and GAP-051 in `docs/quality/scorecard.md` are closed by this decision: there's no guard left to close their holes.
- ADR-0077 is superseded. ADR-0026's permission rules, ADR-0075's allows and asks, and ADR-0101's asks are removed with it; ADR-0026's "main protection" ruleset stays.
- Follow-up: allows go back into `.claude/settings.json` as needed, after testing, each in its own PR.
- What gets harder: nothing in Claude Code stops an agent reading a secret file or running a destructive command; only the instructions, the rulesets and the scans stand there.

## Pillars affected

- **Security:** weaker at the agent's machine: no deny rules on secret files and no prompts before destructive commands. Unchanged on GitHub: the rulesets with no bypass and the secret scans.
- **Operational excellence:** no rule or guard to maintain, and no routine prompts from the kit's settings.

## Sources

- owner, 2026-11-30
