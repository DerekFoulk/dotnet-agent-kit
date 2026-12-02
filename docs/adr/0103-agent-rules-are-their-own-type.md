# ADR-0103: Agent rules are their own type of rule

- **Status:** Accepted
- **Date:** 2026-11-30

## Context

ADR-0090 decision 16 orders an app's rules, highest first: a developer's own preferences (personal or team, in ADR-0091, not yet written), the kit's defaults (rules the owner adopted in his own words), then the authorities (quoted word for word, at their words' strength). Decision 17 (PR 169) moves each agent-written part of the 93 carried-over rules that the owner never adopted in his own words to `docs/proposals/`, with no gates; the 22 rules that were only proposed before ADR-0090, with ARC-009 and OPS-004, wait for a second pull request. Decision 18 says each developer can decline any kit default, or swap it for an alternative, in their preferences.

Some rules don't fit that picture. They don't govern the app's design or the team's way of working. They govern how an AI agent behaves in the repo: don't hide a problem from a check, report with evidence, ask before something destructive. Nobody needs to be asked about them at onboarding. The owner, 2026-11-30:

- "these feel like 'rules'- which are organized and enforced by who defined the 'rule'... shouldn't this be an 'agent rule' or some such and enforced without prompting the user (with or without a card during kit onboarding with the user)?"
- "'Agent Rule' as in 'an agent-created rule approved by me (or perhaps a kit user in their copy of the kit? ... if their agents suggest a rule- maybe that rule should be added to the \"agent rules\"- I don't know, because I also think that we need to keep all of the different types of rules organized separately'"
- "as long as these (or any of the 'Other rules') don't benefit from a card at onboarding... I think some users might opt out of a separate Reviewer agent (DOD-003)... SEC-002 is something that I bet most users would agree with- so that makes it a great candidate."

He also wants every developer able to decline anything (decision 18), and said of a kit user's own agent rules: "I don't want to get too crazy".

Constraints:

- **The freeze** (owner, 2026-11-23, with named exceptions on 2026-11-25): no new rules or checks until the practice run. This ADR adds no new rule: it sorts existing rules and proposals, and the owner adopted the proposals it moves (Decision). Building the type adds checks, so the build pull request needs the owner's named exception, as ADR-0081 and ADR-0095 each had.
- **The hard limits.** AGENTS.md's hard-limit list names SEC-001 and SEC-002 (secrets), and GIT-003 and SEC-003 ("this rule"); SEC-026 holds asks from "Always ask" (removing or weakening a required check falls under main's protection), and GIT-008 states when his yes still holds. Moving any of them, or changing their words, needs the owner's yes at the build pull request's head (ADR-0100).

### The five types of rule

The owner's definitions, 2026-11-30, relayed by his kit session with his approval of the sort ("Yes, apply it"):

- **Kit default:** a code, tool, workflow or process choice the kit recommends to every developer, where a reasonable developer might choose otherwise. It has no card of its own; it applies unless the developer declines it in their preferences file (decision 18).
- **Agent rule:** how an AI agent must behave (honesty, integrity, safety, leaving decisions to the person). A check may read the code to enforce one (STY-025's generated-code ban), but the rule is about what the agent may do.
- **Personal preference:** one developer's taste, kept in their preferences file (ADR-0091).
- **Authority rule:** a verbatim quote from an authority.
- **Proposal:** not adopted.

**Cards are onboarding, not rules.** The owner, 2026-11-30: "I think 'kit defaults' and cards were intended for onboarding of the user to establish how they wish to utilize the kit. We ask them questions to understand what we're building, which tools they want to use, etc. I didn't intend on presenting cards for individual rules (outside of that which made sense to do during onboarding)". So a card is an intake question (`templates/app-intake.json`) about what's being built and which tools and workflow the developer wants. A kit default is touched by an intake answer only where that answer makes it matter, through the `when` conditions and scopes rules already have (How it works, point 4).

"Agent rules" here means this type of rule, not the agent rule files `Build-AgentRules.ps1` generates in `.claude/rules/` and `.github/instructions/`, which hold every type.

Who drafted the words doesn't decide the type: an agent-drafted rule about design that the owner adopts is a kit default, and one about agent conduct is an agent rule. Each quotes its approver's adopting words in `origin` (decision 17's test).

## Options

### Option 1: A separate type in its own place, ranked with the kit defaults (recommended)

Agent rules move out of their topic files in `docs/standards/` and out of `docs/proposals/` into their own file, `docs/standards/agent-rules.md`, keeping their IDs. They rank with the kit defaults, since both are rules the owner adopted: the order stays developer preferences, then the owner's rules (agent rules and kit defaults), then authorities. They apply from the start, with no question asked. A developer can decline one in their preferences file, except the parts that state a hard limit.

- **Trade-offs:** Keeps the types apart, as the owner asked, and enforces them with no onboarding question. It needs one new `basis` value, one file and one section in the generated rule files. Nothing about how gates judge strength changes: `Select-WarningDiagnostic` already treats every rule that isn't an authority's as the owner's.
- **Reversibility:** Easy. Each rule keeps its ID, so moving one back is a file move and a `basis` change.
- **Risk:** Low. Until ADR-0091 exists, nobody can decline any rule; that's the gap decision 18 already records.

### Option 2: Option 1, ranked above the kit defaults

The same type, with its own rank between developer preferences and kit defaults.

- **Trade-offs:** It would let an agent rule win a conflict with a kit default. None of the agent rules lists a build diagnostic, and none conflicts with a kit default, so the rank would protect nothing today and would add a fourth layer to AGENTS.md's order and a third to `Select-WarningDiagnostic`'s two (owner, outside).
- **Reversibility:** Easy.
- **Risk:** Low, but it's machinery with no input (CRF-004). Rejected for now; revisit if a real conflict appears.

### Option 3: Keep them as kit defaults, flagged "no card"

Add a `card: false` field to kit defaults, and leave them where they are.

- **Trade-offs:** The smallest change. But the types stay mixed in one file, which the owner said he doesn't want ("we need to keep all of the different types of rules organized separately").
- **Reversibility:** Easy.
- **Risk:** Medium. A flag is easy to set wrongly, and nothing reads as a different kind of rule.

### Option 4: Agent rules as a floor, above developer preferences

No developer can decline an agent rule.

- **Trade-offs:** The strongest guarantee, but decision 16 dropped the floor ("a developer's own preferences ... should override the 'non-negotiables'"), and decision 18 lets every developer decline anything. Rejected.
- **Reversibility:** Medium.
- **Risk:** High: it contradicts two of the owner's rulings.

## Recommendation

Option 1: a separate type keeps the types apart, applies without asking, and ranks where the owner's other rules already do, so it adds no new layer.

### How it works

1. **Place.** `docs/standards/agent-rules.md`, a file of its own beside the topic files, so every tool that reads rules already reads it, until ADR-0090's move into `docs/rules/` lands; then each agent rule goes to its layer's own file, `docs/rules/<layer>/agent.md`, beside `authority.md` and `kit.md` (STY-025 in the C# layer, the rest in `method`). One place at a time, never both.
2. **Rank.** With the kit defaults: developer preferences, then the owner's rules, then authorities. No change to `Select-WarningDiagnostic`.
3. **Strength.** From the approver's words, like every other rule. Where his words hold no directive word, the adoption question names the strength, and the option label he picks records it (decision 17's rule for picked options).
4. **Onboarding.** No rule, of any type, has a card of its own, and rules carry no `card` field. The intake asks what's being built and which tools and workflow the developer wants; an answer reaches a kit default only where it makes that default matter. "Onboarding questions" below maps what the intake already asks, and the two questions proposed.
5. **Declining.** Any kit default or agent rule, card or not, only in the developer's or team's preferences file (ADR-0091), with a reason, and listed where the app's rules are listed, as a loosening is (decision 16). Some parts can't be declined: every ask in "Always ask", which means SEC-003's asks and SEC-026's both-mode asks, not its review-mode ones (decision 18's last point); and the release-PR and hard-limit-yes parts of SEC-003, GIT-003 and GIT-008. Since ADR-0102 removed the permission rules and the command guard, only GitHub's rulesets back some of them (force-pushing or deleting `main`, moving a release tag); the rest, GIT-003's release-PR and hard-limit parts among them, rest on the rule's text and `finish-work` step 5.
6. **A kit user's own agent rules,** kept light: when the user's agent suggests one, it puts the wording to the developer in the chat, and on their yes, in their own words, it's written to the app's own agent-rules file, which the kit's sync never writes. A suggestion they don't take isn't written down. Offering one back to the kit is an issue on the kit's repo, and the owner decides. Since no kit user needs this yet, it's built when the first one does, not in the build pull request.
7. **IDs.** Rules keep their IDs. Where a rule splits, the first part listed keeps the ID and the other takes the next free ID in its topic at build time (today STY-024, STY-025, DOD-012 and ARC-025; COM-010 is next free). STY-005 keeps the test-project exemption it held when the owner saw it, so its new rule and the `!` label take new IDs; STY-021, which PR 169 removed before it reached main, isn't reused. Where two merge, the survivor keeps its ID and the other retires, never reused.
8. **Wording.** In shipped rules, "the owner" becomes "the developer" (owner, 2026-11-30), since an app's rules speak to whoever develops it.

### The sort

Approved by the owner on 2026-11-30 ("Yes, apply it"), which is his adopting words for every rule it adopts. IDs and places are as on PR 169's head `cbd6b812`, which already holds SEC-001 and GIT-006 as kit defaults and STY-005's four parts as agent rules with their layer pending; PR 169 adopts nothing else (agreed with its session, 2026-11-30).

| ID | Statement, short | Now | Becomes |
|---|---|---|---|
| SEC-003 | Agents ask before destructive steps, money, cloud, making anything public, changing main's protection, weakening a secret scan, installing; never merge a release PR or publish a release | kit default | **agent rule** |
| SEC-026 | Asks beyond SEC-003, in both modes and in review mode | proposal | **agent rule** |
| GIT-003 | Agents merge only as the working mode allows; never a release PR; a hard-limit change only on the owner's yes | kit default | **agent rule** |
| GIT-008 | The owner's yes for a hard-limit change holds while that change stays as he saw it | proposal | **agent rule** |
| DOD-002 | Report done only with evidence; say "not verified" where something wasn't | proposal | **agent rule** |
| DOD-005 | Every review finding is analyzed, addressed and resolved with the right status | kit default | **agent rule**, `when: has-code-review` (a reviewer agent's, GitHub Copilot's PR review or a person's) |
| DOD-010 | A finding left unfixed is won't fix only with the owner's OK (review mode) or the agent's reason (auto mode) | proposal | **agent rule** |
| DOD-011 | A bot-written PR keeps its description; the agent posts the template's sections as a comment before merging | proposal | **agent rule**, for bot PRs only |
| DOD-007 | Every CI gate passes, docs and ADRs in the same PR; a should rule's failed test is fixed, never skipped to hide it | proposal | split: **kit default** (gates and docs, DOD-007) and **agent rule** (never skipped to hide it, DOD-012) |
| CRF-022 | A safety net that stays is labelled where it lives, with its reason | proposal | **agent rule** |
| CRF-023 | A design known to be worse is never shipped as good enough without saying so; the PR names the better design and plans it | proposal | **agent rule**, whole |
| STY-005 | Each `!` outside a test project carries the safety-net label; test projects may use it unlabelled; no hand-made generated-code marker, except EF Core migrations and `.resx` designers | four parts, each "agent rule, adopted by the owner 2026-11-30, layer pending" (PR 169) | split three ways: **kit default** (the `!` label, STY-024, without "outside a test project"); **kit default, should** (the test-project exemption, keeping STY-005); **agent rule** (the generated-code ban with its exceptions, STY-025) |
| ARC-012 | Recommend the industry-standard option; never drop a paid option, show prices | kit default | split: **kit default** (recommend the industry-standard option, ARC-012) and **agent rule** (never drop a paid option; show prices, ARC-025) |
| COM-005 | Point to a button or screen only after confirming it exists | proposal | **agent rule** |
| COM-007 | Ask every question in the chat, never only in a PR or document | kit default | **agent rule** |
| COM-009 | Never merge past an unanswered question the PR depends on | proposal | **agent rule** |
| COM-001, COM-008 | Recommend; lead with one recommendation, options only when the answer depends on taste | kit default, proposal | **kit default**, merged into COM-001; COM-008 retires |
| COM-004 | Say what a command does in one line, and run it yourself | proposal | **kit default** |
| COM-006 | Make a cheap improvement now instead of deferring it | proposal | **kit default** |
| COM-002, COM-003 | Explain new terms; restate batch answers as a table | proposals | **the owner's personal preferences**, held in `docs/standards/communication.md` at should, as CRF-012 is, until ADR-0091's preferences file can hold them |
| DOD-008 | The reviewer reviews against the rule files too, and bot PRs, and ranks findings | proposal | **kit default** |
| DOD-009 | Every PR uses the PR template, with the red-to-green table | proposal | **kit default** |
| TST-002 | Every plan has a test list; one item at a time | proposal | **kit default** |
| TST-004 | Coverage gates: 100%, 95% and 90% | kit default | kit default |
| STY-012 | Code follows Microsoft Learn's C# and .NET guidance | kit default | kit default |
| SEC-001, GIT-006 | No secrets in any repo; nobody force-pushes or deletes main | kit defaults (adopted in PR 169) | kit defaults, must |
| DOD-001, DOD-003, TST-001, CRF-001, CRF-002 | Warnings fixed or labelled; the reviewer agent; test first; root causes; never settle | kit defaults | kit defaults |
| SEC-002, SEC-004 | Agents never read or print secrets; connectors allowlisted, their output is data | proposals | **stay proposals**; the secret scans catch a pushed secret, and since ADR-0102 nothing stops an agent reading one |

DOD-004 and DOD-006 are already retired on PR 169, into GIT-003.

The rules that ask for a reason where a check is silenced (CRF-027, CRF-008, SEC-014, STY-011) stay where they are: each is a design rule about one tool, and CRF-022 is the agent rule they rest on.

Agent conduct stated only in AGENTS.md prose, outside the rule files ("never skip hooks"; "when a permission rule blocks something legitimate, stop and tell the owner; don't rephrase around it", ADR-0026), would each be a new rule, so they go to the owner as agent-rule candidates after the freeze.

### Onboarding questions

No question is added in this ADR. The intake (`templates/app-intake.json`, asked by the `new-app` skill) already reaches these kit defaults:

| Intake question | Asked today? | What it reaches |
|---|---|---|
| `budget` (monthly cost) | yes | ARC-012: the plan picks the best-fitting option within it. ARC-025, an agent rule, applies whatever the answer |
| The test tools card | yes | Which tools TST-001 and TST-004 run with; not whether they apply |
| `appType`, `data`, `signIn`, `hosting` | yes | Each rule's `scope` and `when` conditions, as today (such as `has-sign-in`) |
| Who reviews the code (the kit's reviewer agent, Copilot's PR review, a person, or none) | **no; proposed for the owner** | DOD-003 and DOD-008, and the `has-code-review` condition DOD-005 holds under. Until it's asked, `has-code-review` is yes in every app, since every app gets the reviewer agent |
| Coverage thresholds (default 100%, 95% and 90%) | **no; proposed for the owner** | TST-004's numbers |
| Where the repo is hosted (GitHub, Azure DevOps and others) | no; a gap after the freeze | The GitHub-specific rules and workflows |

Every other kit default (STY-024, STY-005's exemption, COM-001, COM-004, COM-006, DOD-001, DOD-003 until its question exists, DOD-007, DOD-008, DOD-009, TST-001, TST-002, CRF-001, CRF-002, SEC-001, GIT-006, STY-012) is asked about by no question; a developer who wants otherwise declines it in their preferences file (decision 18). The two proposed questions change the intake, so they wait for the owner's yes, and for the freeze to end or his named exception.

## Decision

Accepted on 2026-11-30, relayed by the owner's kit session. Option 1, with the five types and the sort above ("Yes, apply it"). His answers along the way:

| Question | His answer |
|---|---|
| STY-021 (now STY-005's parts) | First "Agent rule with card, yes", then split in the final sort: the `!` label a kit default with a card, the generated-code ban an agent rule (no card, by the card ruling below). "Outside test projects" leaves the statement: "the separate exemption should handle the test project vs. not test project behavior" |
| STY-005 | "Kit default as a 'should'... Card IF (and only if) the main rule's card results in a user adopting the 'main rule'." Superseded by the card ruling below: no card |
| DOD-005 | Holds only where a review exists (a reviewer agent, Copilot's PR review or a person), by a `when` condition |
| SEC-004 | "I don't want to control connectors right now": all of it stays a proposal |
| SEC-002 | "Proposal, please": it stays a proposal |
| SEC-001 | "Needs to be adopted. I don't believe a card is necessary for this during onboarding.": a kit default at must, with no card, made in PR 169 |
| GIT-006 | A kit default at must, with no card, made in PR 169 |
| The sort | "Yes, apply it" |
| Cards (2026-11-30, after the sort) | Cards are onboarding questions, not per-rule: "I didn't intend on presenting cards for individual rules (outside of that which made sense to do during onboarding)". "No card on these, please" for STY-024, STY-005 (the exemption), COM-001, COM-004 and COM-006; "I don't think this needs a card" for DOD-007, DOD-008, DOD-009, DOD-001, DOD-003, TST-001, CRF-001 and CRF-002 |
| The build (2026-12-02) | Asked whether to hold it until after the practice run: "Build it first". Asked to approve its three check changes (Test-RuleSources' `basis: agent` checks, the code shape check's STY024 and STY025 codes, and the `has-code-review` condition) as his named exception to the freeze: "Yes, approve them" |
| Whether "Yes, apply it" adopts each proposal in the sort (2026-12-02) | "Yes, it counts". A deliberate exception to ADR-0090 decision 17, which doesn't count a pick that answers a list at once: he reviewed these rules one by one first, each one's wording and strength, and ruled on several by name, so it isn't the blanket yes decision 17 guards against. Each adopted rule's `origin` quotes "Yes, apply it" with this confirmation |

## Consequences

- **Files:** `docs/standards/agent-rules.md`, copied into an app with the rest of `docs/standards/`; later each layer's `agent.md` (How it works, point 1). COM-002 and COM-003 stay in `docs/standards/communication.md` at should, as CRF-012 does, until ADR-0091's preferences file can hold them; then they move to the owner's personal layer and leave the shipped rules.
- **Schema:** a third `basis` value, `agent`, allowed only in the agent-rules file, with `origin` required (decision 17's test); and the condition `has-code-review` in `conditions.yml`. No `card` field on any rule.
- **No rule reader changes.** The file is in `docs/standards/`, which `Build-AgentRules.ps1`, Test-RuleSources, Test-Scorecard, Test-RuleQuotes and Build-AuthoritiesPage already read. So `rule-strength.json` lists its rules, `Select-WarningDiagnostic` doesn't change, and `Get-RuleEntry` (`KitRuleStrength.psm1`), which throws on an ID it can't find, finds the IDs Test-CodeShape's STY005 findings split into: STY024 (the label) and STY025 (the generated-code ban); STY-005 keeps the test-project exemption, which reports nothing.
- **Generator:** `Build-AgentRules.ps1` writes `.claude/rules/agent-rules.md` from the file as from any topic file, and AGENTS.md (and the template app's) gets an "Agent rules" section holding its rule block.
- **Checks:** Test-RuleSources accepts `basis: agent` (layer owner, an owner or ADR source, like a kit default), rejects it outside the agent-rules file and any other basis inside it, and rejects an agent rule with no origin. The code shape check reports an unlabelled `!` as STY024 and a hand-made generated marker as STY025, where both were STY005. These are new checks, built on the owner's named exception to the freeze ("Build it first" and "Yes, approve them", 2026-12-02).
- **Wording:** shipped rules say "the developer" for "the owner" (How it works, point 8).
- **AGENTS.md:** "Whose rules win" names the five types, with agent rules beside kit defaults, and says their hard-limit parts can't be declined. The template app's AGENTS.md gets the same.
- **Hard limits:** moving SEC-003, SEC-026, GIT-003 or GIT-008, and rewording them, changes text that states them, so the build pull request needs the owner's yes at its head (ADR-0100). `finish-work` step 5's list of hard-limit files adds `docs/standards/agent-rules.md` in the same pull request; ADR-0090's later move into layers updates that list and the check to each layer's `agent.md`. The asks themselves, and their enforcement, don't change.
- **Order of work:** after PR 169 merges, one pull request builds the type test-first (schema, generator, checks, AGENTS.md), then moves the sorted rules.
- **Not built yet:** a kit user's own agent-rules file, until one needs it; declining, until ADR-0091; the two proposed intake questions (Onboarding questions), until the owner says yes.
- **Gap, after the freeze (not a rule):** the intake asks where the repo is hosted (GitHub, Azure DevOps and others; owner, 2026-11-30). Today the kit assumes GitHub. It goes on the scorecard as a gap.
- **What gets harder:** each new rule must be sorted into one of five types. "The five types of rule" above is the guide.

## Pillars affected

- **Security:** SEC-003 and SEC-026 apply in every app without asking, and their hard-limit parts can't be declined. SEC-001 applies without asking, as a kit default.
- **Operational Excellence:** each type of rule is in its own place, so a reader sees at once whether a rule is about an agent's conduct, the kit's choice, an authority's or their own.
- **Reliability, Cost Optimization, Performance Efficiency:** no change.

## Sources

- owner, 2026-11-30 and 2026-12-02
- owner, 2026-11-29 (ADR-0090 decisions 16 and 17; "Let them become proposals")
- owner, 2026-11-23 and 2026-11-25 (the freeze, and its named exceptions)
- ADR-0090, decisions 16 to 18; ADR-0102 (the permission rules and the command guard removed); ADR-0100 (the owner's yes only for the hard limits); ADR-0081 and ADR-0095 (freeze exceptions)
