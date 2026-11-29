# ADR-0099: Ask rules start at the command they name, and reads of repo settings don't ask

- **Status:** Accepted
- **Date:** 2026-11-28

## Context

The owner, 2026-11-28: agents "ask me for permission to run a minimum of 3 commands per turn", for work he already asked for. He wants a prompt only for the floor's steps: deleting, force-pushing, releases, installs, money, cloud, secrets and main's protection ("Always ask" in AGENTS.md). He'd said the same on 2026-11-11 ("only ask me before something destructive and/or for releases").

Each tool result in a Claude Code transcript records how its permission was decided (`permissionDecision`). The prompts are the ones the owner decided. From 2026-11-20 to 2026-11-28, across every session of this repo, subagents included, 81 calls prompted out of 7,409 decisions:

- 63 were routine commands caught by an ask rule in `.claude/settings.json`;
- 7 were the floor: 2 `gh repo delete`, 3 edits of `.claude/settings.json`, and 2 `gh api` writes (a PUT and a POST);
- 10 were the agent's own `AskUserQuestion`, and 1 was the app's own policy for starting a session;
- none came from the auto mode classifier, which doesn't prompt; it blocked 3 calls.

The 63 by the rule that caught them:

| Rule | Prompts | What it caught |
|---|---|---|
| `*gh api*rulesets*` | 25 | GET reads of rulesets |
| `*gh api* -i*` | 11 | a `grep -i` later in a line that holds `gh api` |
| `*gh api*visibility*`, `*allow_*merge*`, `*private*` and others | 7 | `--jq` reads of repo fields |
| `*gh release *` | 4 | `gh release list` and `gh release view` |
| `*git *push*--de*`, `*git *push* -d *` and others | 6 | `git checkout --detach` or `ls -d` after a plain push, on the same line |
| `*/..*`, `*\..*` | 6 | commit messages and scripts that quote a parent segment |
| others | 4 | one each |

Claude Code applies ask rules before allow rules and in every mode, auto included (code.claude.com/docs/en/permissions, permission-modes). A `*` matches any text, so a rule that starts with `*` matches a command anywhere in a line, and a rule's words match a `--jq` filter or a later command as readily as the command's own options. The rule doesn't need the leading `*` to catch a chained command. Claude Code's permissions page, "Compound commands": "Deny and ask rules apply when any subcommand matches them, including a command nested inside a subshell, a command substitution, or a control-flow body such as a `for` loop", with `cd /tmp && git clean -f` as its example. For PowerShell, Claude Code "checks each command in a compound command independently". The command guard (ADR-0077) also resolves each command of a line and asks for each one an ask rule covers.

`gh api` sends a GET unless it's given a method (`-X`, `--method`), a field (`-f`, `-F`, `--field`, `--raw-field`) or `--input` (gh's manual, `gh api`). A rule for a write's flags therefore covers every write. A rule for a resource's name (`rulesets`, `visibility`) adds only reads. `-i` is `--include`, which prints the response's headers; only joined with `X`, `f` or `F` does it write (`-iXPUT`, `-ifbody=x`).

## Options

### Option 1: Keep the rules, and keep routine commands from tripping them

- **Trade-offs:** No rule change. Agents would have to keep rule words out of every routine line: no `grep -i` near `gh api`, no reading rulesets. This is the 2026-11-11 workaround, and it didn't hold: the 63 prompts came after it.
- **Reversibility:** Nothing to undo.
- **Risk:** High that prompts go on.

### Option 2: Start each ask rule at the command it names, and drop the rules that only catch reads

- **Trade-offs:** The push, `gh repo`, `gh release` and `gh api` asks start at `git`, `gh repo`, `gh release` and `gh api`, so another command on the line can't trip them. The seven `gh api` resource-word rules and `*gh api*DELETE*` go: the write-flag rules cover every write. `*gh api* -i*` becomes the joined forms that write (`-iX`, `-if`, `-iF`, `-ii`). `*gh release *` becomes `create`, `edit`, `delete` and `upload`. The parent-segment asks start where an allowed kit script does (`./`, `.\`, `& `, `pwsh `), which is the only place a parent segment leaves `tools/` (ADR-0075). A read with one (`ls ../x`) no longer asks. Claude Code's own checks and the Read deny rules still apply to it.
- **Reversibility:** Easy: put the old rules back.
- **Risk:** Low. A whole line that starts with an asked command still matches past its end, as before. A floor step anywhere in a line still asks, by Claude Code's subcommand matching and by the guard. AgentConfig.Tests.ps1 proves this for 16 floor steps in 12 chained forms.

### Option 3: Drop the ask rules and rely on the auto mode classifier

- **Trade-offs:** The fewest prompts. But the classifier judges each call by itself, the owner can't read or test what it decides, and review mode would lose its asks.
- **Reversibility:** Easy.
- **Risk:** High: the floor would rest on a model's judgment, not on a rule the kit tests.

## Recommendation

Option 2: it removes the routine prompts the transcripts show and keeps every floor step asking, with tests for both.

## Decision

Accepted by the owner, 2026-11-28 ("Yes, build 1-6"), as audit items 1 to 5. Item 6, trimming the 27 Playwright-install spellings, was dropped. The replay below showed it saves no prompt: its one prompt came from a rule matching past `./`, which a trim can't fix.

## Consequences

- `.claude/settings.json` has 155 ask rules, up from 152, all as narrow as or narrower than the rules they replace. 72 rules are rewritten to start at their command, and the 16 resource-word and `DELETE` rules are removed. The 2 `-i` rules become 8, the 2 `gh release` rules become 8, and the 3 parent-segment rules become 10. AgentConfig.Tests.ps1 has two new tests. One checks that each routine shape from the transcripts matches no ask rule and leaves the guard quiet. The other checks that each floor step, alone and chained, still asks at both layers.
- Replayed through the guard's matcher, 37 of the 63 routine prompting commands from 2026-11-20 to 11-28 no longer prompt. 2 still prompt by a rule: one quotes `--input` on a `gh api` line, the other quotes `playwright.ps1 install`. The other 24 prompt by the command guard alone, which wasn't live when they ran. 16 hold a variable in a `gh api` argument, 5 run PowerShell code inside the command, 1 is a PowerShell comma list given to `gh release`, 1 is a path the guard couldn't check, and 3 are `gh api graphql -f` reads that look like a mutation. These go to GAP-051. All 7 floor prompts still prompt.
- `gh api graphql -f query=...` still asks, read or mutation. Claude Code's wildcards have only `*`, with no character class or "not", and an ask rule wins over any allow rule. A rule therefore can't tell a query from a mutation, or from a REST write with a field named `query` (`gh api repos/o/r/issues -f query=x` is a POST). Review threads are read without a prompt through `Get-OpenFinding` (`KitReview.psm1`), which is allowed.
- An app gets the same rules through `Export-KitApp`.
- ADR-0075's parent-segment asks and ADR-0077's examples of `*/..*` now read as the start-anchored forms.

## Pillars affected

- **Security:** every floor step still asks, alone or chained, tested in both shells. Reads of repo settings and releases no longer ask; they change nothing.
- **Operational excellence:** fewer prompts for routine work, so the owner's yes means something when it's asked for.

## Sources

- owner, 2026-11-11 and 2026-11-28
- https://code.claude.com/docs/en/permissions, "Compound commands" and "PowerShell", retrieved 2026-11-28
- https://code.claude.com/docs/en/permission-modes, retrieved 2026-11-28
- https://cli.github.com/manual/gh_api, retrieved 2026-11-28
