# ADR-0102: Agent rules are their own type of rule

- **Status:** Proposed
- **Date:** 2026-11-30

## Context

ADR-0090 decision 16 orders an app's rules, highest first: a developer's own preferences (personal or team, ADR-0091, not yet built), the kit's defaults (rules the owner adopted, in his own words), then the authorities (quoted word for word, at their words' strength). Decision 17 (PR 169) moved every agent-written part the owner never adopted in his own words to `docs/proposals/`, with no gates. Decision 18 says every kit default can be declined or swapped per developer, so a kit default is a choice the new-app intake can put on a card.

Some rules don't fit that picture. They don't govern the app's code or the team's way of working. They govern how an AI agent behaves in the repo: don't read secrets, don't hide a problem from a check, report with evidence, ask before something destructive. They aren't a choice anyone needs a card for. The owner, 2026-11-30:

- "these feel like 'rules'- which are organized and enforced by who defined the 'rule'... shouldn't this be an 'agent rule' or some such and enforced without prompting the user (with or without a card during kit onboarding with the user)?"
- "'Agent Rule' as in 'an agent-created rule approved by me (or perhaps a kit user in their copy of the kit? ... if their agents suggest a rule- maybe that rule should be added to the \"agent rules\"- I don't know, because I also think that we need to keep all of the different types of rules organized separately'"
- "as long as these (or any of the 'Other rules') don't benefit from a card at onboarding... I think some users might opt out of a separate Reviewer agent (DOD-003)... SEC-002 is something that I bet most users would agree with- so that makes it a great candidate."

He also wants every developer able to decline anything (decision 18), and said of a kit user's own agent rules: "I don't want to get too crazy".

Constraints:

- The freeze on new rules runs until the practice run. This ADR sorts existing rules and proposals into a new type; it adds none. A candidate below that needs new wording is marked "after the freeze".
- Moving SEC-003 or GIT-003 changes text that states the hard limits (AGENTS.md, "Working modes"), so the pull request that moves them needs the owner's yes at its head.
- This ADR builds on PR 169 (decision 17). Nothing is built until PR 169 merges and the owner confirms the sort in the table below.

### What an agent rule is

An **agent rule** governs how an AI agent behaves in a repo, not what the app's code or the team's process looks like. It passes both tests:

1. **It's about the agent's conduct**: integrity (no gaming or hiding a check, no hand-made exception without a label), secrets, honest reporting, and the steps an agent must leave to a person.
2. **It doesn't benefit from a card at onboarding**: there's no real alternative a developer would pick instead. If a reasonable developer might want something different (another review process, another commit style, another way of being talked to), it's a kit default or a preference, with a card where the intake has one.

Who drafted the words doesn't decide the type: an agent-drafted rule about code style that the owner adopts is a kit default, and an agent-drafted rule about agent conduct he adopts is an agent rule. Like a kit default, an agent rule quotes its approver's own adopting words in `origin` (decision 17's test): the owner's for the kit's agent rules, the developer's or team's for their app's own.

## Options

### Option 1: A separate type, ranked just below a developer's preferences, declined only in the preferences file (recommended)

Agent rules live apart from kit defaults (`docs/agent-rules/`), with their IDs kept. The order becomes: developer preferences, agent rules, kit defaults, authorities. They apply from the start, with no card. A developer can still decline one, but only by writing it in their preferences file (ADR-0091) with a reason; it's never offered as a choice, and the decline shows wherever the app's rules are listed.

- **Trade-offs:** Matches both of the owner's asks: no card, and every developer can still decline anything. Keeps the types apart, as he asked. Costs a third `basis` value, a folder, a section in the generated rule files and a rank in `Select-WarningDiagnostic`.
- **Reversibility:** Easy. Each rule keeps its ID, so moving one back to the kit defaults is a file move and a `basis` change.
- **Risk:** Low. The ranking above kit defaults rarely matters, since agent rules and kit defaults seldom speak to the same thing; where they do (CRF-022's label against DOD-001's), the integrity rule winning is what the owner wants. Until ADR-0091 exists, nobody can decline any rule, agent rule or kit default; that's the same gap decision 18 already records.

### Option 2: Keep them as kit defaults, flagged "no card"

Add a `card: false` field to kit defaults, and leave them where they are.

- **Trade-offs:** The smallest change: one field and a check. But the types stay mixed in one file, which the owner said he doesn't want ("we need to keep all of the different types of rules organized separately"), and a reader can't tell an agent's conduct rule from the kit's design choice without reading every field.
- **Reversibility:** Easy.
- **Risk:** Medium. A flag is easy to set wrongly and nothing reads as a different kind of rule.

### Option 3: Agent rules as a floor, above developer preferences

No developer can decline an agent rule.

- **Trade-offs:** Strongest guarantee. But decision 16 dropped the floor ("a developer's own preferences ... should override the 'non-negotiables'"), and decision 18 lets every developer decline anything.
- **Reversibility:** Medium: a floor would need its own enforcement before it could be removed again.
- **Risk:** High: it contradicts two of the owner's rulings. Rejected.

## Recommendation

Option 1: a separate type keeps the types apart and enforces them with no card, and declining one through the preferences file keeps every developer's right to decline anything.

### How it works

1. **Rank.** Developer preferences, then agent rules, then kit defaults, then authorities. A diagnostic or test an agent rule enforces is judged by the agent rule's strength over a kit default's or an authority's, as decision 16 already does for kit defaults over authorities.
2. **Strength.** It comes from the approver's words, like every other rule. Where his words hold no directive word, the adoption question names the strength and the option label he picks records it (decision 17's rule for picked options).
3. **No card.** No intake card or preferences question offers an agent rule as a choice. Code review checks that, since there's no rule-level card to test today.
4. **Declining one.** Only in the developer's or team's preferences file (ADR-0091), with a reason, never by a card. The decline is listed where the app's rules are listed, as a loosening is (decision 16). As with kit defaults (decision 18), declining an agent rule never removes an ask in "Always ask" or the hard limits: those stay enforced by configuration (the deny rules, the command guard, the rulesets).
5. **A kit user's own agent rules,** kept light:
   - The kit's agent rules arrive in an app at `docs/agent-rules/kit.md`, managed by the kit's sync like `docs/standards/`.
   - The app's own go in `docs/agent-rules/own.md`, which the kit's sync never writes, with IDs `OWN-001` upward, a prefix the kit never uses.
   - When the user's agent suggests one, it puts its wording to the developer in the chat. On their yes, in their own words, it's written to `own.md` with those words in `origin`. A suggestion they don't take isn't written down anywhere: no proposals file for the app's own agent rules.
   - Offering one back to the kit is an ordinary issue on the kit's repo; the owner decides.

### Candidate table

"Card?" asks whether a developer would benefit from choosing at onboarding. A candidate with "yes" stays where it is. IDs and statements are as on PR 169's head `74c038d0`.

| ID | Statement, short | Now | Card? | Recommendation |
|---|---|---|---|---|
| STY-021 | Outside test projects, each `!` carries the `// CRF-001 safety net: <reason>` label; no hand-made generated-code marker, except EF Core migrations and `.resx` designers | proposal | no | **Agent rule** (adopted 2026-11-30) |
| STY-005 | Test projects may use `!` without the label | kit default, must | no | **Agent rule**, as STY-021's exception (adopted 2026-11-30) |
| SEC-002 | Agents never read, print or store secrets, or retrieve credentials; sign-in is the developer's | proposal | no | **Agent rule**, once the owner adopts its words |
| SEC-003 | Agents ask before destructive steps, money, cloud, making anything public, changing main's protection, weakening a secret scan, installing; never merge a release PR or publish a release | kit default, must | no | **Agent rule** (hard limits: the move needs his yes at the build PR's head) |
| GIT-003 | Agents merge only as the working mode allows; never a release PR; a hard-limit change only on the owner's yes | kit default | no: the mode inside it is already the developer's switch | **Agent rule** (hard limits, as SEC-003) |
| DOD-002 | Report done only with evidence; say "not verified" where something wasn't | proposal | no | **Agent rule**, once he adopts its words |
| DOD-005 | Every review finding is analyzed, addressed and resolved with the right status | kit default | no: it applies whenever there's a review | **Agent rule** |
| CRF-022 | A safety net that stays is labelled where it lives, with its reason | proposal | no | **Agent rule**, once he adopts its words |
| DOD-007 | Every CI gate passes, docs in the same PR; a should rule's failed test is never skipped to hide it | proposal | the gate and docs part: yes | **Split, after the freeze**: "never skip a test or check to hide a failure" becomes an agent rule; the rest stays a proposal |
| COM-005 | Point to a button or screen only after confirming it exists | proposal | no | **Agent rule**, once he adopts its words (honest reporting) |
| COM-007 | Ask every question in the chat, never only in a PR or document | kit default | no | **Agent rule** (don't bury a question) |
| COM-009 | Never merge past an unanswered question the PR depends on | proposal | no | **Agent rule**, once he adopts its words |
| COM-001, COM-002, COM-003, COM-004, COM-006, COM-008 | Lead with a recommendation; explain new terms; restate answers as a table; say what a command does and run it; make cheap fixes now; options only for taste | kit default (COM-001) or proposals | yes: how an agent talks is each developer's taste | **Stay**; the owner's own preferences once ADR-0091 holds them |
| DOD-003 | An independent reviewer agent reviews every branch, at most 3 rounds | kit default | yes: some users opt out | **Stays a kit default** |
| DOD-008, DOD-010, DOD-011, GIT-008, SEC-026 | Reviewer details; won't-fix by mode; a bot PR's evidence comment; a hard-limit yes holds while unchanged; asks beyond SEC-003 and review-mode asks | proposals | depend on DOD-003 or the working mode | **Stay proposals** |
| DOD-001 | Every warning fixed or labelled; nothing reaches main with a failing required check | kit default | yes: a warnings policy is a team's choice | **Stays a kit default** |
| DOD-004, DOD-006 | A release PR is the owner's | kit default | no | **Retire into GIT-003**, as decision 17 says |
| SEC-001 | No secrets in any repo | proposal | no, but it governs the repo, not the agent | **Stays a proposal**; SEC-002's "never store" covers the agent's part |
| CRF-001, CRF-002 | Fix root causes, never a workaround; never settle | kit default | yes: craft taste | **Stay kit defaults** |
| TST-001, TST-002 | Test first; one test-list item at a time | kit default, proposal | yes: a workflow choice | **Stay** |

Found outside the rule files, agent conduct stated only in AGENTS.md prose: "never skip hooks" (Git) and "when a permission rule blocks something legitimate, stop and tell the owner; don't rephrase around it" (ADR-0026). Each would be a new rule, so they wait for the freeze to end, then go to the owner as agent-rule candidates.

## Decision

Left for the owner.

## Consequences

- **Files:** `docs/agent-rules/kit.md` holds the kit's agent rules, with their IDs kept; an app also gets `docs/agent-rules/own.md`, which the kit's sync never writes. New kit agent rules after the freeze take `AGT-NNN`.
- **Schema:** a third `basis` value, `agent`, allowed only in `docs/agent-rules/`; `origin` is required on it, with the approver's own words (decision 17's test).
- **Generator:** `Build-AgentRules.ps1` writes an "Agent rules" section ahead of the kit defaults in AGENTS.md's rule block and `.claude/rules/`, and `rule-strength.json` records each rule's type so `Select-WarningDiagnostic` can rank it.
- **Checks:** Test-RuleSources rejects `basis: agent` outside `docs/agent-rules/`, an agent rule without its approver's words, and an `OWN-` ID in the kit. Gates report through `Write-RuleFinding` as today.
- **AGENTS.md:** "Whose rules win" gets the four-layer order. The template app's AGENTS.md gets the same, and a line on `own.md`.
- **Hard limits:** moving SEC-003 and GIT-003 changes text that states them, so the build PR needs the owner's yes at its head (ADR-0100). The asks themselves, and their enforcement, don't change.
- **Order of work:** after PR 169 merges and the owner confirms the table, one PR builds the layer test-first (schema, generator, checks, AGENTS.md), then moves the confirmed rules in.
- **What gets harder:** a reviewer must decide, for any new rule, which of four types it is. The two tests above are the guide.
- **Depends on ADR-0091** for declining: until a preferences file exists, no agent rule can be declined, as with kit defaults today.

## Pillars affected

- **Security:** SEC-002 and SEC-003 apply in every app by default, with no card that could switch them off by accident.
- **Operational Excellence:** the four types are each in their own place, so a reader sees at once whether a rule is an agent's conduct, the kit's choice, an authority's or their own.
- **Reliability, Cost Optimization, Performance Efficiency:** no change.

## Sources

- owner, 2026-11-30
- owner, 2026-11-29 (ADR-0090 decisions 16 and 17)
- ADR-0090, decisions 16 to 18; ADR-0091 (preferences, proposed); ADR-0100 (the owner's yes only for the hard limits)
