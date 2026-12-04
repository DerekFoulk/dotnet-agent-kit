# ADR-0090: Rules live in technology layers, each source in its own file, each rule with a strength

- **Status:** Accepted
- **Date:** 2026-11-18

## Context

The owner on 2026-11-18 asked for two things.

- **Rules kept apart by where they come from:** "The Microsoft rules and my personal preferences (again) should not be conflated in any way. Clear delineation, please."
- **Rules organized by meaning:** "I kind of want to organize/separate general C# rules (for example) that should/will be enforced in all of our supported projects. Organizations/semantics are important to me. Conventions that are intuitive."
- **A catalog, not a waiting list:** "I am just seeing our efforts here as an opportunity to create a repository of rules/recommendations/suggetions, etc. Why are these rules 'proposed' and not just rules?" He then approved strength levels in place of "proposed" ("Yes, add them").

After PR 1 (ADR-0082 to ADR-0088), the rules are organized like this:

- **Files:** 293 rules in force or proposed, in 19 topic files in `docs/standards/` (code-style, security, data and the rest), plus one retired rule. The ID prefix follows the file (STY, SEC, DAT and so on).
- **Source:** each rule's `basis` says where it comes from. Of the 293, 175 are `authority` (a quoted page) and 118 are `preference`.
- **Mixed files:** 10 of the 19 files hold both kinds. For example, code-style.md has 5 authority and 13 preference rules, and security.md has 10 and 15. So a reader can't tell from a file what kind of rule it holds.
- **Two kinds of preference:** `preference` lumps together two different things:
  - the kit's method, which its guarantees depend on: TDD, Git, review, the definition of done;
  - the owner's own taste, which another developer may reasonably choose differently: CRF-011's limits, the rule of ten, `var` style, test libraries.
- **Scope:** `scope` is `core` or a list of app types (web-api, blazor, maui). "Core" holds 168 rules, from C# naming to Git rules to Azure SQL guards. "General C# rules" have no home of their own: they're spread across csharp.md, code-style.md and craft.md.
- **Status mixes two questions.** `status` is `accepted`, `proposed` or `retired`. ADR-0002 makes everything an agent adds `proposed` until the owner accepts it, and AGENTS.md says a proposed rule isn't in force. At PR 1's head (ed0ae5c), 163 of the 293 are proposed: 138 `authority` rules and 25 `preference` rules. The 138 quote their source word for word, and the quote check finds every quote on its page. So they're proposed only because an agent typed them up, not because their content is in doubt. Meanwhile `status` says nothing about how strongly a rule applies, though the sources themselves say it. Microsoft's Framework Design Guidelines prefix each guideline with `Do`, `Consider`, `Avoid` or `Do not`, and RFC 2119 defines MUST, SHOULD and MAY for requirement texts.

The kit hasn't released v0.1.0, and no app depends on a rule ID yet. Changing the layout or the IDs is cheapest now.

## Options

### Option 1: Technology layers, with each rule source in its own file (recommended)

- **Layers instead of `core`.** A layer is the technology a rule is about: `csharp`, `dotnet`, `aspnetcore`, `efcore`, `blazor`, `web-api`, `maui`, and cross-cutting ones where an authority isn't tied to one framework: `web` (OWASP, HTTP API design), `ui` (WCAG) and `github` (Actions, Dependabot, rulesets).
- **The app types map to layers.** `docs/standards/app-types.yml` maps each app type to its layers, for example `web-api: [csharp, dotnet, aspnetcore, web, github, web-api]`. A choice in the app's profile adds a layer: EF Core adds `efcore`, so a MAUI app on sqlite-net doesn't get EF Core's rules. A future WPF type lists `[csharp, dotnet, github, ui, wpf]` and gets the C# and .NET rules without anyone copying them.
- **A rule that spans two layers** lives in the more specific one and is tagged with the other. For example, an EF Core rule that holds only in ASP.NET Core apps (a DbContext per request) goes in `efcore`, tagged `aspnetcore`, and an app gets it only when it has both layers. The tag is a field (`also: [aspnetcore]`), which Test-RuleSources checks names a real layer.
- **One folder per layer, one file per source.** The authority rules go in `docs/rules/<layer>/authority.md`, and the kit's method in `docs/rules/<layer>/kit.md`. Rules that belong to no technology, such as Git, the definition of done and communication, go in `docs/rules/method/`. The owner's taste leaves the kit's rules altogether, for the preferences file (the next ADR). A file holds one source, and a check fails one that doesn't.
- **IDs stay as they are** (amended by the owner on 2026-11-25; see decision 2). A rule keeps its ID for life when it moves to its layer's file: SEC-017 lives in `docs/rules/aspnetcore/authority.md` and is still SEC-017. The prefix keeps saying the rule's topic (SEC, DAT, STY, CRF and so on), which is how the scorecard groups rules; the folder says its technology layer. A new rule takes the next free number for its topic. A retired rule's ID is never reused. Nothing outside `docs/rules/` changes for the move: no rename map, no grace period, no rewritten references.
- **Each rule has a strength, in place of "proposed".** A new `strength` field says how strongly a rule applies, and `status` keeps only `accepted` and `retired`.

  | Strength | Taken from the source's wording | A gate on it | The reviewer |
  |---|---|---|---|
  | `must` | DO, DO NOT, MUST, MUST NOT, never, required; OWASP ASVS's "Verify that"; "always" as an instruction ("Always dispose..."), the opposite of "never" (the owner, 2026-11-27: decision 10); SHALL, as RFC 2119 has it (the owner, 2026-11-28: decision 14) | fails the PR | ranks a breach Blocking |
  | `should` | CONSIDER, AVOID, SHOULD, SHOULD NOT, recommended, prefer; added at the build: a plain imperative ("Use X") on a page of recommendations | warns on the PR | ranks a breach Should fix |
  | `consider` | MAY, can, optionally, and tips | none: the rule is advice in the agent's instructions | ranks it Consider |

  - **Authority rules take their strength from their own quote,** so they're in force once the quote check passes, with no wait on the owner. A check fails a `must` whose quote holds no must-word, so an agent can't make a source sound stricter than it is. Where a page's wording is weaker than the kit wants, the rule keeps the page's strength, and a kit rule says what the kit adds ("authority" says only what the page says, owner 2026-11-17).
  - **The kit's own additions start at `should`.** An agent can add one, and it warns, so it's visible on every PR. Only the owner moves one to `must`, which records his name and date in `ratified`. That keeps ADR-0002's safeguard: no agent can write a rule that fails an app's CI.
  - **The owner's taste** is in his preferences file (the next ADR), where each preference takes a strength of his choosing.
  - **ADR-0089's mechanism carries over.** Its `Write-RuleFinding` warns or fails by status. Here it reads strength, so `Get-RuleStatus` becomes `Get-RuleStrength`, and its tests change with it.
- **Generated output in sections.** Each agent's rule files are generated in sections:
  1. "Microsoft Learn and other authorities", one subsection per layer;
  2. "The kit's method";
  3. "Your preferences".

  Each line is tagged with its origin, for example `[Microsoft Learn: ASP.NET Core]`, `[OWASP]`, `[kit]` or `[your preference]`, and a line a preference overrides is shown with the override.
- **The scorecard stays topical.** Quality areas such as Security and Tests stay the scorecard's view, listing rules from any layer. Layers are where a rule lives; areas are how good an app is.
- **Trade-offs:** gains and costs.
  - Gains: "where does a C# rule go" has one answer, and an app's rules are the union of its layers. A new app type is a list of layers plus its own. Source and topic never mix in a file.
  - Costs: every rule moves to a new file. A cross-cutting concern such as security is split across layers (web, aspnetcore, efcore), so security rules no longer sit in one file. The scorecard's Security area still gathers them, and the IDs' topic prefixes still say which rules are security rules.
- **Reversibility:** easy. Only files move; every ID and every reference to one stays.
- **Risk:** low. Paths that name `docs/standards/` change, and the existing checks find any missed one.

### Option 2: Keep the topic files and split each by source

- Each topic file splits in two, `security.authority.md` and `security.kit.md`, and the owner's taste moves to the preferences file. `scope` becomes `layers: [csharp, aspnetcore]`, a list of tags with the same names as Option 1's layers, and app-types.yml maps app types to layers the same way.
- **Trade-offs:** gains and costs.
  - Gains: IDs stay as they are, so nothing outside docs/standards changes except what `scope` becomes. A topic's rules stay in one place, which suits a reviewer reading "everything about security".
  - Costs: "general C# rules" are still spread over csharp, code-style and craft. Each is tagged `csharp`, but nothing groups them. A rule's home is its topic, and its layer is a tag the reader must look for. That falls short of the owner's "organize/separate general C# rules".
- **Reversibility:** easy.
- **Risk:** low, but the owner's semantic ask is only partly met.

### Option 3: Organize by publisher

- `docs/rules/microsoft-learn/<doc set>/`, `docs/rules/owasp/`, `docs/rules/w3c/` and so on, mirroring `docs/inventory/`, plus `docs/rules/kit/`.
- **Trade-offs:** gains and costs.
  - Gains: the source is the folder, so it can't be mixed by construction. A page re-read maps straight to a folder.
  - Costs: what applies to my app becomes a question of publishers, not technologies. OWASP's rules apply to web-api and blazor, and Microsoft Learn's .NET doc set holds C#, libraries and hosting together. An app type would list publishers and doc sets, which is less intuitive than technologies.
- **Reversibility:** medium.
- **Risk:** medium. A publisher that covers several technologies needs tags anyway, so it ends up as Option 1 or 2 with a different folder name.

## Recommendation

Option 1. It's the only one that gives "general C# rules" a home of their own, keeps every file to one source, and lets a new app type pick up shared rules by listing layers. Keeping every ID means no reference anywhere changes.

## Decision

Approved by the owner: Option 1, with recommendations 1 to 8 below (decision 8: "Yes to both") ("Approve all six" for 1 to 6, "Yes, add them" for 7). Decisions 10 to 16 are his rulings of 2026-11-27 to 2026-11-29; decision 9 is his 2026-11-29 answer to the build's proposal (decision 13 also records the build's design under his fourth answer). Each question, with the recommended answer he approved:

1. **Layers and their names.** Take the list above: csharp, dotnet, aspnetcore, efcore, blazor, web-api, maui, web, ui, github, plus `method` for the kit's own rules. Recommended: yes, since each is a technology a developer already knows by that name.
2. **IDs stay as they are.** Approved on 2026-11-18 as "renumber by layer, with a rename map", then reversed by the owner on 2026-11-25 ("Keep the IDs") on the agent's revised recommendation. The reasons: stable IDs are the convention (Microsoft's analyzer IDs such as CA1822, OWASP ASVS requirement numbers and CWE numbers never change when their categories move); the topic prefix and the layer folder are two separate groupings, and both survive; and renumbering would have touched every ADR, the scorecard, skills, tests, code comments, BannedSymbols messages and the inventory, with a rename map and a grace period, for a benefit only in how an ID reads.
3. **Profile choices add layers.** EF Core adds `efcore`. Recommended: yes, since otherwise a MAUI app on sqlite-net gets EF Core's rules.
4. **The owner's taste leaves the kit's rules** and moves to his preferences file in the next ADR, and the kit keeps only the floor, authority rules and its method. Recommended: yes, as his 2026-11-15 and 2026-11-18 asks say, once the preferences ADR gives CI a repo file to read.
5. **ADRs keep their text.** With decision 2 reversed, every rule ID an ADR names stays valid, so no ADR changes and no rename map is needed. (Approved on 2026-11-18 as "ADRs keep their old IDs, resolved through renames.yml".)
6. **A rule that spans two layers** goes in the more specific layer, tagged with the other. Recommended: yes, since the more specific technology is where a reader looks first.
7. **Strength replaces "proposed".** `must`, `should` or `consider`, from the source's wording; the kit's own additions start at `should`, and only the owner promotes one to `must`. Approved by the owner on 2026-11-18 ("Yes, add them"). The table of words above is the agent's mapping and is open to his changes.
8. **Every rule stands on its own** (proposed 2026-11-18, after SEC-007; approved by the owner: "Yes to both"). The owner: "I want to be confident that the rules make sense and stand on their own with only the contents of the rule(s)... Let's be vigilant with this going forward."
   - A rule that holds only for some apps says so in a `when:` field, in terms the app profile records: has sign-in, has a database, serves an HTTP API, holds personal data.
   - The generator gives an app only the rules whose `when` holds for it, and a rule's gate skips with a reason where it doesn't.
   - A check fails an authority rule whose quote states a condition ("for a server-side app where...", "if the app...") that the rule has no `when` for. The reviewer checks the same in a kit rule.
   - SEC-007 was the case in point. It dropped SEC-017's condition, "most or all endpoints require authentication", so a public site would have had to fake a sign-in policy. It's retired.
   - PR 2 touches every rule anyway, so the move is where each rule gets its `when`, once. That isn't a re-review of the rules' content.
9. **Rules accepted before strengths keep today's behavior until their origin is traced** (proposed by the build on 2026-11-25 as a carry-over at `must`; the owner, 2026-11-29: "Yes, unchanged", after asking "Are these personal preferences or authoritative (like Microsoft) rules/recommendations?"). His answer keeps the 93 rules' gates exactly as they are today, with no change in behavior, but it doesn't decide their strength. `ratified: ADR-0090` marks each as origin not yet traced, and the agents' rule files say "must for now, origin not yet traced". A separate tracing pull request, before v0.1.0, places each rule by decision 16: as an authority's quoted rule, as a kit default the owner adopted, or in a developer's preferences, and an agent's proposal moves off the rule files to their own list. What follows is the build's original proposal, kept for the record. Every kit rule the owner had accepted (`status: accepted`, `basis: preference`) is in force and gated today, so it starts at `must`, with `ratified: ADR-0090` recording that his acceptance carried over. Starting it at `should` would turn its gates into warnings. A kit rule that was only proposed starts at `should`, as decision 7 says, and the owner promoted OPS-004 and ARC-009 to `must` on 2026-11-25. An authority rule takes its quotes' strength whatever its old status.
10. **"Always" is a must-word, and every rule has one strength** (the owner, 2026-11-27, answering decision 7's addition: "Must, split the mixed 7").
    - "Always" given as an instruction ("Always dispose...") makes a rule a must, as the table above says.
    - A rule whose quotes mix a must instruction with softer ones is split in the second pull request, the move into layers. The must sentences keep the rule's ID. The softer sentences become a new `should` rule with a new ID. No retired ID is ever reused.
    - Until that split, a mixed rule stays a `must`, its strongest clause's strength.
    - The owner named seven mixed "always" rules: ASP-017, BLZ-016, BLZ-021, DAT-019, DAT-023, MAU-011 and MAU-014. Two he took for single instructions are mixed too:
      - CS-022 also says "transfer ownership explicitly", a plain imperative, which counts as should;
      - SEC-023 also says "Avoid using generic methods..." and "Allow changes only to the object's properties that should be updated".

      BLZ-005 and CS-038 are the only `must` rules whose every quote is an "always" instruction.
    - Beyond those, the build found more mixed rules with a mechanical test. 62 authority `must` rules have a quote with a softer word (should, recommend, prefer, avoid, consider, best practice, important, ideally) and no must-word, SEC-023 and the seven included:
      - API-007, ARC-017, ARC-019;
      - ASP-002 to ASP-012, ASP-015, ASP-016, ASP-017, ASP-020, ASP-021, ASP-023;
      - BLZ-002, BLZ-009, BLZ-010, BLZ-012, BLZ-016, BLZ-019 to BLZ-022, BLZ-024, BLZ-026;
      - CRF-020;
      - CS-011, CS-026, CS-030, CS-034, CS-035, CS-039;
      - DAT-010, DAT-014, DAT-018 to DAT-020, DAT-023, DAT-024;
      - HST-002, HST-003;
      - MAU-011 to MAU-014, MAU-016;
      - OPS-007, OPS-012, OPS-015;
      - SEC-018, SEC-019, SEC-023, SEC-024, SEC-025;
      - SUP-014, UI-004.

      With CS-022, that's 63 candidates, all left at `must` until the second pull request splits them. That pull request confirms each one by reading it, because the test misses a plain imperative (CS-022's) and can count a "should" that describes rather than instructs.
    - The split pass also lists, for the owner to decide, each rule whose "always" is a firm instruction not worded as one, such as DAT-009's "it's important to always use asynchronous APIs". The build decides none of them itself.
11. **A quoted rule is enforced to the degree its source says** (the owner, 2026-11-27 and 2026-11-28).
    - **The 23 rules he had ratified that their quotes make `should`** ("Should, per Microsoft") stay `should`: API-009, API-011, ARC-015, ARC-018, CRF-014 to CRF-018, DAT-009, DAT-015, OPS-008, OPS-009, OPS-010, SEC-016, SEC-022, STY-007, STY-010, STY-013, STY-017, STY-018, SUP-013 and TST-010. His earlier `ratified` doesn't raise them.
    - **A `should` rule's gate warns, whatever kind of gate it is** ("Warn, Microsoft's degree"). Only a `must` rule's gate fails CI. That covers a check script, a build analyzer and a test, and it reverses the "As built" note under Consequences, which said that a build or test gate fails whatever its rule's strength. An analyzer gate warns through its documented severity, with no WarningsAsErrors for its IDs. A test gate reports a warning annotation in place of a failure. The strengths pull request builds both, test-first.
12. **SEC-008 is split** (the owner, 2026-11-28: "Split it"), in the second pull request.
    - One part becomes a quoted authority rule: an API validates each access token's signature, issuer, audience and lifetime. Its sources are Microsoft's JwtBearer documentation and the matching OWASP ASVS 5.0 requirement, its number and wording checked on the page, and its strength comes from their words. The shared `TokenTests` enforce it.
    - The other part stays a kit rule: Entra ID by default, no stored passwords or self-issued tokens, and an ADR for any other scheme. Its strength is the owner's call.
    - SEC-008's ID stays on whichever part fits it better, and the other part gets a new ID.
13. **How a `should` rule's gate warns** (the owner's answers of 2026-11-28 to the build's four questions, and the design the build chose under his fourth).
    - **Everywhere, the kit's own tests included** ("Warn there too"): the sample's and the web UI fixture's tests, and the kit's Pester tests that check the kit itself against a `should` rule, warn like an app's.
    - **DOD-001 still means no warning is left** ("Fix or label each"): CI shows a `should` rule's finding as a warning, and before a pull request is done its agent fixes each one, or labels it where it lives as a reasoned exception (CRF-001). A failed test has no such label, and a skip would hide it, so a failed test of a `should` rule is fixed. Naming one for the owner in place of a fix would be a new exception to DOD-001, which is his call (review rounds 8 and 9 of the strengths pull request). DOD-001's and STY-004's statements say so.
    - **STY-013's nullable warnings only warn**, as decision 11 makes them. STY-005's checks, a `must`, still fail.
    - **A diagnostic a `must` rule requires stays an error.** The owner's rules rank above outside authorities ("Whose rules win"), so an analyzer ID that a `must` rule also requires fails as before. That keeps IDE1006 and IDE0290 errors (STY-014), and CA1051, CA1002 and CA2227 (STY-009's Design and Usage rules), though STY-007 and CRF-014 name them too. STY-003 and STY-005 only turn analyzers and nullable checking on, so they don't hold a diagnostic at error. A rule lists the IDs whose findings are its own in `diagnostics`, and Build-AgentRules writes the IDs only `should` rules list into a generated block of `Directory.Build.props`, as `WarningsNotAsErrors` (the compiler's list, under `TreatWarningsAsErrors`) and `MSBuildWarningsNotAsErrors` (MSBuild's, under `MSBuildTreatWarningsAsErrors` and CI's `-warnaserror`). The nullable warnings are listed by code, since MSBuild's list doesn't read the compiler's `nullable` group. CI's format check leaves the same IDs out, so it doesn't fail on them either.
    - **A test gate warns through the test's own trait** (the build's call, under the owner's "separate step, not a hidden skip"). A test that enforces a rule carries `[Trait("Rule", "<id>")]` (xUnit) or the rule's ID as a Pester tag. CI runs every test once, as before, with coverage, and xUnit writes its XML report, which keeps each test's traits. `Test-TestReport.ps1` then reads the reports: a failed test whose rules are all `should` rules is a warning annotation naming the rule, through `Write-RuleFinding`; any other failure (a `must` rule's test, a test with no rule, an assembly error, a crash, an unknown rule ID) fails the step. `Invoke-KitTests.ps1` does the same for the kit's Pester tests, and CI runs them through it. That's one run, not two, so coverage and the time a run takes don't change, and a failure is never hidden as a skip.
    - **A CI step on a `should` rule** (SUP-009's SBOM) runs with `continue-on-error`, and a last step reports its outcome through `Write-RuleFinding`, so it fails again if the rule becomes a `must`.
14. **SHALL is a must-word** (the owner, 2026-11-28: "Yes, SHALL is must"), as RFC 2119 says ("MUST", "REQUIRED" and "SHALL" are an absolute requirement). Test-RuleSources already counted it, so no rule's strength changes.
15. **A test that keeps must rules' tests from silently skipping names no rule** (the owner, 2026-11-28: "Always fail"). The sample's `WithoutDockerACiRunFails` checks the helper that makes CI fail, not skip, the SQL Server tests when Docker is missing, and some of those enforce must rules (SEC-019's repository checks, DAT-007's database check). So a failure of it fails every run, whatever DAT-005's strength.
16. **Every rule carries its exact origin, and an app's rules follow a layered order** (the owner, 2026-11-29). In his words: "We shouldn't be restating anything that any source says... The 'Must' or 'Should' (or other) should be [derived] from the exact quoted verbiage- not by one-off labeling." And: "personal or team preferences that are more (or less) strict than the authoritative source(s)... should be via the preferences layer." He first said the strongest strength should win in an app, then replaced that with the layered order below, and dropped the floor: "a developer's own preferences (including mine as the creator of the kit) should override the 'non-negotiables'. We are the authority, ultimately, in what we do and should have the ability to override an AI's interpretation (or each other's interpretation) of what the 'law, safety, security, privacy, licenses' do or do not say or mean." He added that the kit isn't meant to give legal advice or license compliance analysis.
    - **Origin:** each rule names exactly where it comes from: an organization and its page's URL, the owner, or an agent.
    - **Authority rules:** quoted, never restated, with a strength that comes from the quote's own words, never from a label.
    - **The order, highest first:**
      1. a developer's own preferences, personal or team, which can tighten or loosen a rule, with a stated reason when they loosen it;
      2. the kit's defaults: the rules the owner adopted, labelled as the kit's choice;
      3. the authorities, quoted, at the strength of their own words.
    - **No floor layer.** Nothing sits above a developer's preferences. This pull request keeps SEC-001, SEC-002 and SEC-005 enforced as they are today, and adds no floor wording.
    - **Agents' proposals:** they leave the rule files for a separate list, until the owner adopts one.
    - **What changes later, as the build reads his ruling:** the order replaces AGENTS.md's "Whose rules win" (floor, owner, outside authorities), and decision 13's "a diagnostic a `must` rule requires stays an error" becomes a case of a kit default ranking above an authority. The tracing pull request (decision 9) makes those file changes and places the 93 rules; this pull request only records the ruling.

17. **The 93 carried-over rules are settled by one policy** (the owner, 2026-11-29, relayed by his kit session: he chose "Yes, one rule" over reviewing them one by one). A trace of each rule's exact origin (git history, the PRs, the corrections log, the ADRs and his own typed messages, with an adversarial check of each owner call) found 1 rule his own (GIT-001), 1 that looked like a restatement of a quoted rule (API-013, which proved stricter than its source), 23 agents' proposals and 65 mixed, with 3 config rows. The policy:
    - **A restated part** folds into the quoted rule: an existing one where there is one, or a new quoted rule with its page's URL and verbatim words, at the strength those words give (ARC-020, ARC-021 and TST-013 are new). The kit rule points to it by ID instead of restating it. Retired IDs are never reused.
    - **Tightened the same day.** The owner, on seeing the trace: "I do not remember explicitly approving these individual rules. In fact, I don't recall seeing ANY of them ever... They can and should be rules if they're sourced from Microsoft Learn or another authoritative source. All must have a source, quote, strength, etc. ... and we should validate those. If they're verified as valid rules with all of that information, then keep them, else they could be made into proposals. I certainly did not author those, nor explicitly approve them (intentionally)." So a blanket answer ("Yes, accept them"), approving or merging a pull request, or an agent's auto-mode merge isn't adopting a rule. What replaces the first version's "approved by the PR" and "stricter kit clause" bullets:
      - **A kit default** keeps only the parts his own words state, or that he explicitly adopted in his own words as a specific item an agent put to him ("2) GitHub Flow is fine", "Sounds good. Do so."). Its `origin` quotes those words, and Test-RuleSources rejects an agent part without them. Where an agent put one specific choice to him as a question and he picked its option, the option's label he picked ("Yes, 7 and 14", "Ratify and enforce (Recommended)") counts as his words for that one part; a pick that answers a list of items at once doesn't. The answers he gave on 2026-11-29 through his main session ("Yes, all stay as musts - but I want to check them first", "Yes, adopt it as mine") are recorded the same way, as agent parts he approved, since they answer an agent's question.
      - **A part a verified quote covers** becomes, or points to, a quoted rule at the quote's own strength (eight are new: API-014, API-015, ARC-023, SEC-027 to SEC-030 and STY-022, besides ARC-020, ARC-021, STY-019 and TST-013). A rule left with nothing of his retires, and its ID is never reused (API-013, and DOD-004 and DOD-006, whose release-PR words GIT-003 already holds).
      - **Everything else is a proposal** in `docs/proposals/`, with a strength from its own wording: a source with no directive word, and an agent's specifics with no source. A rule whose parts all went there keeps its ID as a proposal (55 of the 89), so a check that still reports it skips the finding with a notice, and its gate comes back by itself if he adopts it (`Write-RuleFinding`, `rule-strength.json`'s strength `proposal`). Kept rules' other parts are 31 new proposals.
      - **The hard limits.** His answer, 2026-11-29: "Let them become proposals": SEC-002 and SEC-005, are proposals now. SEC-001 and GIT-003's "nobody force-pushes main" (now GIT-006) were too, until he adopted them on 2026-11-30 ("Needs to be adopted. I don't believe a card is necessary for this during onboarding...", "This needs to be adopted. No card needed, I think."): both are kit defaults at must, with no onboarding card. Their enforcement (the deny rules, the command guard, the secret scans, the rulesets) is configuration and stays, and AGENTS.md's hard-limit list, which says which changes wait for his yes, is unchanged. (The deny rules and the command guard went on 2026-11-30, by the owner's decision in ADR-0102.)
      - **Strength.** The 16 kept rules whose words aren't directive stayed must until he checked them. He did on 2026-11-30: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults." So 13 stay kit defaults at must, CRF-012 is his personal preference at should (until a preferences file can hold it, decision 18), and OPS-003 retires into OPS-007, which quotes Microsoft's must. STY-005's four agent-written parts (the safety-net label on each `!`, the test-project exemption, the ban on a hand-made generated marker, and its EF Core and .resx exceptions) he adopted as agent rules ("Make it and the exemption 'agent rules'", "3 and 4 are acceptable for sure- as 'agent rules'"); they stay enforced as before, labelled "agent rule, adopted by the owner 2026-11-30, layer pending (agent-rules ADR)", until a separate ADR gives agent rules a layer of their own. Nullable on and no #nullable directive are STY-013's. GIT-004 is his: "Yes, adopt it as mine".
      - **Configuration stays.** A `.editorconfig`, `nuget.config` or `.globalconfig` setting stays as it is when the rule that described it became a proposal. Four diagnostics change only because the must rule that listed them moved: IDE1006 now warns, since only STY-007 (a should) lists it, and CA1002, CA1051 and CA2227, since only CRF-014 (a should) does.
    - **The one part he never approved**, STY-015, becomes a proposal in `docs/proposals/`, with a strength from its own wording and no gate.
    - **The config rows** stop being rules: STY-001 and STY-006 retire, and STY-014 keeps only its Async-suffix exceptions. The `.editorconfig` is the kit's configuration, started from dotnet/runtime's (his words: "Let the .editorconfig be what it is, don't use any of them as 'rules'"). The one deliberate config change: `var` follows Learn's convention (STY-002, a quoted must, and STY-019, a should; his words: "Yeah, I think that's good").
    - **Checks:** Test-RuleSources checks `origin` (an owner part quotes his words, on a day its `owner, YYYY-MM-DD` sources name; an agent part quotes his adopting words, with when and where; a check of what's written only, so code review confirms the words are his and adopt that part), checks `docs/proposals/`, and no longer accepts the floor layer or `ratified: ADR-0090`. Build-AgentRules drops the "origin not yet traced" label and lists proposals in `rule-strength.json`, and `Select-WarningDiagnostic` applies decision 16's order: a kit rule's strength decides a diagnostic over an authority's.
    - **Not in this pull request:** the 22 rules that were only proposed before ADR-0090 (`basis: preference`, `strength: should`, no `ratified`), with ARC-009 and OPS-004, which the owner made must on 2026-11-25. They need the same trace, and several have gates (CRF-011's code shape, ARC-010's UI projects, SEC-008 to SEC-010's tests), so moving them changes what CI runs; a second pull request traces and moves them, and makes `origin` required on every kit default. After the practice run, the owner will demote any kit default that got in the way.

18. **Every kit default can be declined** (the owner, 2026-11-30, relayed by his kit session): "I want to ensure that they can elect to not use any and all of them, though (by choosing alternatives or by indicating that they don't want to use the default or any alternative (somehow)." A kit default is the kit's choice, not a requirement, so each developer can decline any of them, or swap one for an alternative, in their own preferences (the first layer, decision 16). This is a requirement the preferences ADR (ADR-0091) must meet; this ADR doesn't build it:
    - every kit default can be declined, or replaced by an alternative, per developer (and per team), with no kit default exempt;
    - declining one says so where the app's rules are listed, as a loosening does (decision 16);
    - where declining a default switches off kit machinery that depends on it, the kit says so at that moment and names what stops working. For example, without GIT-004's Conventional Commits, release-please can't work out the next version, so releases have to be versioned by hand;
    - the hard limits stay outside this: declining a kit default never removes an ask in "Always ask" or AGENTS.md's hard limits.

The build lands in two pull requests: strengths and `when` first, with the rules still in `docs/standards/` and `scope` unchanged, then the move into layers, which replaces `scope: core`.

## Consequences

- **Files:**
  - `docs/standards/` becomes `docs/rules/<layer>/{authority,kit}.md` and `docs/rules/method/`.
  - `app-types.yml` gets `layers`, and the intake's profile names the layers its choices add.
  - Every rule keeps its ID.
- **Checks:**
  - Test-RuleSources fails a file that holds a rule of another source or another layer, and a new rule that reuses a retired rule's ID. It also fails a rule with no `strength`, an authority `must` whose quote holds no must-word, and a kit `must` with neither `ratified` nor an `origin` (decision 17).
  - Every gate reports through `Write-RuleFinding`, which fails a `must`, warns on a `should`, and never runs for a `consider`.
  - As built (decision 13): every gate reports a `should` rule's finding as a warning. The check scripts ADR-0089 lists do it through `Write-RuleFinding`; a build diagnostic does it through the generated block in `Directory.Build.props` and CI's format check (`Invoke-FormatCheck.ps1`); a test does it through its `Rule` trait or Pester tag, which `Test-TestReport.ps1` and `Invoke-KitTests.ps1` judge; and SUP-009's SBOM steps through a last step that calls `Write-RuleFinding`. A diagnostic or test that a `must` rule enforces too still fails: STY-014 keeps IDE1006 an error, STY-009 keeps CA1051, CA1002 and CA2227, SEC-017 keeps the sample's no-token check, API-002 every sample test that asserts Problem Details (its 401, 403, page and body validation checks), API-004 the sample's page cap, DAT-017 the pending model changes check, DAT-007 the sample's database check, OPS-002 the /alive check, ARC-001, ARC-003, CRF-006 and CRF-021 the architecture tests, ARC-012 the intake's label and price check, SUP-008 the Scorecard workflow's pins, and SEC-018, SEC-019, SEC-020 and CRF-006 every test of SEC-008, SEC-009 and SEC-010, since each of those must rules hands its checks to them. A must rule whose enforcement says a should rule's gates or tests check it has those tests as its own, and `tools/tests/RuleTags.Tests.ps1` fails a test that names the should rule without the must rule. The shared token and document checks (`TokenTests`, and `OpenApiDocumentTests`' bearer check) name no rule at all, so they fail in every app, as the owner ruled on 2026-11-27 for SEC-008's and SEC-017's shared checks ("Fix gap, keep failing"): a trait would let an app's profile skip them (SEC-018 and SEC-017 hold only where `has-sign-in`, and SEC-018's scope is web-api) or a should rule warn on them (review round 11). Test-RuleSources fails a `consider` rule that has a gate. `Write-RuleFinding` also skips a rule, with its reason, in an app whose profile says one of its `when` conditions doesn't hold or whose app types its scope doesn't name.
  - AGENTS.md's "Whose rules win" and ADR-0002's "proposed until the owner accepts" change to the strength rule. That's a guardrail text, so the PR needs the owner's yes at its head commit.
  - Build-AgentRules writes the sectioned, tagged output.
  - The pre-commit hook and the reviewer run the same source check before CI (the owner's "instructions and skills, not only CI").
- **What moves where:**
  - **Kit method:** each `preference` rule is sorted, and the kit's method stays as `kit`.
  - **The owner's taste:** it moves to the preferences file, with the list of each call in the PR for the owner. Nothing of his is dropped.
  - **Gates that check taste:** a gate on a rule that moves to preferences (CRF-011's code-shape limits, STY-008) reads its limits or on-switch from the merged preferences, never from a hard-coded value. The preferences ADR settles how. This answers the plan v2 review's blocking item.
  - **How the owner's taste still reaches his apps' CI.** CI has no user preferences file, only what the repo commits, so moving a preference out of the kit depends on the repo's preferences file. For example, New-KitApp and Sync-KitApp would seed the app's committed `.config/preferences.json` from the developer's user file, and CI's gates would read that. The preferences ADR settles the details, and this ADR's move waits for it: until then, a gated rule that moves to preferences would stop gating in CI.
- **References to update:** only paths that name `docs/standards/` (scripts, skills, AGENTS.md, templates, tests, `Export-KitApp`'s copy list). Rule IDs don't change, so the scorecard, code comments, BannedSymbols messages, the inventory and the ADRs stay as they are.
- **What gets harder:** finding "all the security rules" means the scorecard's Security area, not one file.
- **Follow-ups:**
  - the preferences ADR (ADR-0091), which needs the owner's approval first and must meet decision 18: every kit default can be declined or swapped per developer;
  - unsupported app types, each defined by its layers (GAP-048);
  - GAP-049, a fresh app per type in CI, which proves each type's layer list.

## Pillars affected

- **Operational excellence:** an agent's rules say where each comes from, and a person can find a rule by its technology.
- **Security:** the security authorities stay in force and are tagged with their source, and of the former floor rules, SEC-001 is a kit default with its gates (the owner adopted it, decision 17), while SEC-002 and SEC-005 are proposals whose enforcement stays as configuration: the deny rules, the secret scans and the license check (decision 17). A security rule can't be hidden among preferences.
- **Reliability, cost, performance:** none. This changes only docs and offline checks.

## Sources

- owner, 2026-11-18 ("Organizations/semantics are important to me. Conventions that are intuitive")
- owner, 2026-11-18 ("The Microsoft rules and my personal preferences (again) should not be conflated in any way. Clear delineation, please.")
- owner, 2026-11-18 ("I am just seeing our efforts here as an opportunity to create a repository of rules/recommendations/suggetions, etc."; strength levels approved: "Yes, add them")
- owner, 2026-11-15 (three sources of a recommendation; corrections log)
- Microsoft Learn, Framework design guidelines: https://learn.microsoft.com/dotnet/standard/design-guidelines/ ("The guidelines are organized as simple recommendations prefixed with the terms `Do`, `Consider`, `Avoid`, and `Do not`.")
- RFC 2119, Key words for use in RFCs to Indicate Requirement Levels: https://www.rfc-editor.org/rfc/rfc2119
- ADR-0002, ADR-0089
- ADR-0082
- ADR-0084
