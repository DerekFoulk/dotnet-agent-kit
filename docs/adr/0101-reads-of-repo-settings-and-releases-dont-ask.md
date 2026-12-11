# ADR-0101: Reads of repo settings and releases don't ask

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

Claude Code applies ask rules before allow rules and in every mode, auto included (code.claude.com/docs/en/permissions, permission-modes). A `*` matches any text, so a rule's words match a `--jq` filter or a later command as readily as the command's own options.

`gh api` sends a GET unless it's given a method (`-X`, `--method`), a field (`-f`, `-F`, `--field`, `--raw-field`) or `--input` (gh's manual, `gh api`). The rules for a write's flags therefore cover every write, and a rule for a resource's name (`rulesets`, `visibility`) adds only reads. `-i` is `--include`, which prints the response's headers, and is gh api's only boolean short flag (`gh api --help`, gh 2.83.1): it writes only joined with `X`, `f` or `F` (`-iXPUT`, `-ifbody=x`), or repeated before one.

## Options

### Option 1: Keep the rules, and keep routine commands from tripping them

- **Trade-offs:** No rule change. Agents would have to keep rule words out of every routine line: no `grep -i` near `gh api`, no reading rulesets. This is the 2026-11-11 workaround, and it didn't hold: the 63 prompts came after it.
- **Reversibility:** Nothing to undo.
- **Risk:** High that prompts go on.

### Option 2: Drop the rules that only catch reads, and narrow the rest to the forms that write

- **Trade-offs:** The seven `gh api` resource-word rules and `*gh api*DELETE*` go, since the write-flag rules cover every write, and that holds behind any wrapper too. `*gh api* -i*` becomes the joined forms that write (`-iX`, `-if`, `-iF`, `-ii`). `*gh release *` becomes its writing verbs as words: `create` and its alias `new`, `edit`, `delete`, `delete-asset` and `upload`, each after `*gh release*`, so `gh release --repo o/r delete v1` asks and `gh release view v1 --json createdAt` doesn't. The parent-segment asks start where an allowed kit script does (`./`, `.\`, `& `, `pwsh `). That's the only place a parent segment leaves `tools/` (ADR-0075), since a wrapped script isn't allowed by those rules in the first place. A read with one (`ls ../x`) no longer asks; Claude Code's own checks and the Read deny rules still apply to it.
- **Reversibility:** Easy: put the old rules back.
- **Risk:** Low. The push, `gh repo`, `gh release` and `gh api` write rules keep their leading `*`, so each still matches its step behind a runner such as `xargs`, `env`, `sudo` or a shell's `-c` string, as before. A few forms asked on neither layer before this change and still don't: `gh -R o/r release delete` (gh's `-R` before `release`), `Start-Process gh -ArgumentList 'release','delete'` (an array of words), and `env git reset --hard` or `sudo git clean` (those two rules start at `git`). GAP-051 in `docs/quality/scorecard.md` doesn't name them yet; they were sent with the guard's 19 prompts below to the GAP-051 session, for its follow-up PR after this one merges (CRF-002).

### Option 3: Also start each ask rule at the command it names

- **Trade-offs:** Dropping the leading `*` from the push, `gh repo`, `gh release` and `gh api` asks would stop another command on the line from tripping them (6 more of the 63). Claude Code applies ask rules to each subcommand, including one "nested inside a subshell, a command substitution, or a control-flow body such as a `for` loop" (permissions page, "Compound commands"). The command guard resolves the wrappers Claude Code strips. But a floor step behind a runner neither of them strips would no longer ask anywhere, and review round 1 of this ADR's PR found 25 such forms: `xargs -n1 git push origin --delete`, `env`, `sudo`, `eval`, `bash -c '…'`, `find -exec`, `Invoke-Expression`, `Start-Process`, `cmd /c`, and `gh release -R o/r delete`.
- **Reversibility:** Easy.
- **Risk:** High: it lets floor steps run unasked.

## Recommendation

Option 2: it removes 32 of the 63 routine prompts and keeps every floor step that asked before asking, alone, chained or wrapped, as the tests list. Option 3 fails the owner's condition. He said to drop the leading `*` only where a chained floor step could be proved to still ask, and otherwise to keep it.

## Decision

Accepted by the owner, 2026-11-28 ("Yes, build 1-6"), as audit items 1 to 5. Two parts didn't hold up:

- **Item 3, dropping the leading `*`:** reverted after review round 1, under his own condition. The 25 wrapped forms are tests now.
- **Item 6, trimming the 27 Playwright-install spellings:** dropped. The replay showed it saves no prompt: its one prompt came from a rule matching past `./`, which a trim can't fix.

## Consequences

- `.claude/settings.json` has 171 ask rules, up from 152, all as narrow as or narrower than the rules they replace:
  - the 16 resource-word and `DELETE` rules are removed;
  - the 2 `-i` rules become 8, and the 2 `gh release` rules become 24, one ending in ` *` and one bare for each of the six verbs in each tool;
  - the 3 parent-segment rules become 10.
- `tools/tests/AgentConfig.Tests.ps1` has four new tests:
  - each routine shape from the transcripts matches no ask rule and leaves the guard quiet;
  - each of 16 floor steps, alone and chained 9 ways in Bash and 3 in PowerShell, still asks at both layers;
  - 31 floor steps behind a runner, `gh release` with `-R` first, or `gh release new`, ask through a rule or the guard;
  - every push, `gh repo`, `gh release` and `gh api` write ask keeps its leading `*` and matches its step behind `xargs`.
- Replayed through the guard's matcher, 32 of the 63 routine prompting commands from 2026-11-20 to 11-28 no longer prompt. Of the 31 that still do:
  - 12 prompt by a rule:
    - 6 match a push or `gh api` flag later in the line through the leading `*` kept above (3 `--detach` after a plain push, 1 `grep` quoting a `git push --delete`, 1 `ls -d`, 1 `-X`);
    - 3 are `gh api graphql -f` reads;
    - 1 quotes `--input` on a `gh api` line, 1 quotes `-f` on a PowerShell push line, and 1 quotes `playwright.ps1 install`.
  - 19 prompt by the command guard alone, which wasn't live when they ran:
    - 15 hold a variable in a `gh api` argument;
    - 3 run PowerShell code inside the command;
    - 1 is a path the guard couldn't check.
  - The guard's prompts were sent to the GAP-051 session, for its follow-up PR after this one merges.
- All 7 floor prompts still prompt.
- `gh api graphql -f query=...` still asks, read or mutation. Claude Code's wildcards have only `*`, with no character class or "not", and an ask rule wins over any allow rule. A rule therefore can't tell a query from a write: a mutation, or a REST call with a field named `query` (`gh api repos/o/r/issues -f query=x` is a POST), and `-F query=@file` hides the query's text. Review threads are read without a prompt through `Get-OpenFinding` (`KitReview.psm1`), which is allowed.
- An app gets the same rules through `Export-KitApp`.
- ADR-0035's list of `gh api` and `gh release` asks, ADR-0075's parent-segment asks and ADR-0077's examples of `*/..*` read as amended here.
- **Superseded in part by ADR-0102 (2026-11-30):** the owner removed every ask rule counted here, and the command guard. The prompts and tests this ADR lists are gone with them.

## Pillars affected

- **Security:** every floor step that asked before still asks, alone, chained or wrapped, tested in both shells. Reads of repo settings and releases no longer ask; they change nothing.
- **Operational excellence:** fewer prompts for routine work, so the owner's yes means something when it's asked for.

## Sources

- owner, 2026-11-11 and 2026-11-28
- https://code.claude.com/docs/en/permissions, "Compound commands", "Wrappers" and "PowerShell", retrieved 2026-11-28
- https://code.claude.com/docs/en/permission-modes, retrieved 2026-11-28
- https://cli.github.com/manual/gh_api, and `gh api --help` and `gh release --help` (gh 2.83.1), retrieved 2026-11-28
