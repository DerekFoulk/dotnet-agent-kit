# Agent instructions: dotnet-agent-kit

This repo is **dotnet-agent-kit**, a versioned engineering method for .NET repos and coding agents. It holds rules with sources and enforcement, checks, agent instructions and templates. The kit applies its own rules here.

## Whose rules win

The higher layer wins (ADR-0090 decision 16; the owner, 2026-11-29: "a developer's own preferences (including mine as the creator of the kit) should override the 'non-negotiables'. We are the authority, ultimately, in what we do and should have the ability to override an AI's interpretation (or each other's interpretation) of what the 'law, safety, security, privacy, licenses' do or do not say or mean." He added that the kit isn't meant to give legal advice or license compliance analysis):

1. **A developer's own preferences,** personal or team. They can make a kit default or an authority's rule stricter or looser, and loosening one states its reason. That's the target: today a developer's preferences file shapes the new-app intake's defaults (`docs/preferences.md`), and how a preference overrides a rule in force, and how the app's profile shows a loosening, wait for ADR-0091. Every kit default can be declined or swapped for an alternative there, per developer, and the kit says what stops working when one is (ADR-0090 decision 18). A preference quotes the developer's or team's own words, never an agent's. The owner's own taste counts here too.
2. **The owner's rules,** of two types, equal in rank (ADR-0103). **Kit defaults** (`basis: preference`, in each topic's file in `docs/standards/`) are the kit's choices for an app's code, tools and way of working, where a reasonable developer might choose otherwise. **Agent rules** (`basis: agent`, in `docs/standards/agent-rules.md`) say how an AI agent behaves: honesty, safety, leaving decisions to the developer. Neither has an onboarding card of its own: the new-app intake asks what's being built and which tools the developer wants, and an answer reaches a rule only through its `when` and `scope`. Each rule's `origin` says where each part came from (the 24 kit rules that were only proposed before ADR-0090, or that the owner made must on 2026-11-25, get theirs in the next pull request): his own words, with when and where he said them, or an agent's text he approved, with when and where. They're the kit's choice, never labelled as an authority's, and can be stricter or looser than one.
3. **Outside authorities:** Microsoft Learn, the Azure Well-Architected Framework, OWASP and similar, quoted word for word with the page's URL, at the strength the quote's own words give. The more specific source wins; a real conflict goes to an ADR.

Whatever the layer, the hard limits ("Working modes") and "Always ask" still bind every agent: no preference removes an ask. An agent's proposal isn't a rule: proposals live in `docs/proposals/`, with a strength from their own wording and no checks, until the owner adopts one.

Every rule in `docs/standards/` has a **strength** (ADR-0090): `must`, `should` or `consider`. An authority rule takes its strength from its own quotes' words (MUST, DO and "Verify that" give must; SHOULD, AVOID and CONSIDER give should; MAY and "can" give consider), so it's in force once its quotes are on their pages. A rule the kit or an agent adds starts at `should`, and only the owner makes one a `must`, which `ratified`, or an `origin` with his words or his approval, records (ADR-0090 decision 17). Every gate fails on a `must` rule's finding and warns on a `should` rule's, whatever kind of gate it is: a check script, a build analyzer (the IDs the rule lists in `diagnostics`), a test (its `Rule` trait or Pester tag) or a CI step (ADR-0089, ADR-0090 decision 13). A kit default's strength decides a diagnostic over an authority's, so a diagnostic or test a kit `must` rule enforces too still fails, and before a pull request is done every warning is fixed or labelled where it lives (DOD-001). Nothing gates a `consider` rule, which is advice. Anything else an agent suggests is **proposed** until the owner accepts it.

## Working modes

Agents work in one of two modes (ADR-0035). At the start of each task, check which. Read `.agent-mode` at the repo root: it's **auto** unless that file says `review`. `Set-AgentMode.ps1` with no `-Mode` also prints the mode, changing nothing (`./tools/` in the kit, `./.kit/tools/` with `-RepoRoot .` in an app). The file is gitignored, so each person's mode is their own, and each checkout's: a new worktree starts in auto. Switching is the owner's call: ask him before any run with `-Mode` ("Always ask").

- **Auto, the default.** Work through the agreed roadmap without waiting for approval: post the plan in chat, then build it. You may add a dependency that the kit's standards or ADRs, or the official docs they cite, name for the task; say so in the PR. Merge your own PR with a merge commit (`gh pr merge <n> --merge`) once CI has passed at its head commit (every check and run, required or not, except mutation testing, which holds no merge: a red mutation run becomes a fix), the latest `reviewer` round on that commit has no unanswered blocking or should-fix finding (or on the commit before the final round's nit fixes, when those change no behavior and are listed in its PR comment; or, after the third round, the owner has decided each one still open; `finish-work` steps 2 and 5), and the description is complete (for a PR whose description a bot writes, DOD-011's comment at that commit). Then report what merged. You may merge a Dependabot PR the same way when it's only a patch or minor update of NuGet packages, .NET tools, the .NET SDK, pip packages or Docker images; a major update, any update of a 0.x package, a GitHub Actions bump, a Maven (PMD) bump, and a bump of the gitleaks image or the Playwright image are the owner's to merge, and `finish-work` step 5 says how to tell (ADR-0041, ADR-0106). Decide a "won't fix" yourself, with the reason in the reply. "Always ask" still applies. A PR that changes a guardrail merges the same way, with one more step: before you merge, post a PR comment headed "Guardrail change, merged in auto mode" that names the guardrail it changes and its undo (`git revert -m 1 <merge commit>`, in a new PR), and name it in your report (owner, 2026-11-28). The one exception: a PR that changes **the hard limits** needs the owner's yes for that PR (the owner's word for them was "floor"). Ask him in the chat, naming the head commit and what it changes in them, once its final review round is done and CI has passed; on his yes, record it on the PR (`finish-work` step 5) and merge it yourself. His yes holds while the PR's own change to the hard limits stays as he saw it; `finish-work` step 5 says how to compare. The hard limits are what keeps these safe, with everything that states or enforces them. Their asks are "Always ask"'s, which agents follow; since ADR-0102 no Claude Code rule prompts for them:
  - **secrets**: SEC-001 and SEC-002, the secret scans (CI's gitleaks check and `.github/workflows/secret-scan.yml`), and `.gitleaksignore`, which can silence them;
  - **main's protection**: the "main protection" ruleset and the copy `New-KitApp` applies, branch protection, the merge settings, the checks the ruleset requires, and the asks for force-pushing, deleting a branch, and changing rulesets, protection or merge settings (`gh repo edit`, `gh api` writes);
  - **releases**: the "release tags" ruleset and its copy, the rule that release PRs are the owner's (and `finish-work` step 5's check for one), and the asks for publishing a release (`gh release create`, `edit`, `delete` and `upload`);
  - **money and cloud**: the asks before spending money or touching cloud resources;
  - **deletions**: the asks before deleting anything on GitHub or unmerged work (`gh repo delete`, `gh api` writes), rewriting history, `git reset --hard` and `git clean`;
  - **installs**: the asks before installing software or modules on the owner's machine;
  - **visibility**: the asks before making a repo public (`gh repo edit --visibility`, and `gh api` writes to its `visibility` or `private` field; owner, 2026-11-28);
  - **this rule**: this list, and every statement that a change to it needs the owner's yes: this paragraph, "Always ask", GIT-003, SEC-003 and `finish-work` step 5.

  The other guardrails merge with the comment:
  - the "Working modes" or "Always ask" sections, or SEC-003, outside the hard limits;
  - `.claude/settings.json`, which has no permission rules or hooks since ADR-0102 (a rule or hook added back there to enforce a hard-limit step is a change to the hard limits), or the `Set-AgentMode.ps1` script;
  - the `finish-work` skill, the `reviewer` agent, or the code-review instructions (`docs/code-review.md`, which `Build-AgentRules.ps1` turns into `.github/instructions/code-review.instructions.md`), which enforce these rules;
  - a CI check the ruleset doesn't require, other than a secret scan, if removed or weakened;
  - the Dependabot cooldown in `.github/dependabot.yml` (in the kit, the app template's too), if shortened or narrowed;
  - `New-KitApp`'s step that turns on Dependabot alerts and security updates, if removed or weakened.
- **Review.** The owner approves non-trivial plans before work starts, decides each "won't fix", and merges each PR, or says to for that PR. "Also ask in review mode" applies too.

**Release PRs are never merged by an agent, in either mode.** Those are release-please's PRs, on a `release-please--` branch: releases are the owner's (owner, 2026-11-07).

## How to work

Each task runs through these steps, in order. The skills in `.claude/skills/` walk through them; their names are in brackets.

1. **Plan** (`start-work`, `plan-checklist`). State the goal, approach, files touched, and a **test list** (the behaviors to cover). Cover the five Well-Architected pillars: reliability; security, with a short threat model for anything touching data or sign-in; cost; operational excellence, including observability; performance. Add accessibility, data, and docs/ADRs. In review mode, the owner approves non-trivial plans before work starts; in auto mode, post the plan and go on.
2. **Red** (`tdd-cycle`). Turn one item from the test list into a failing test. It must fail on an assertion, not on a crash or a missing type. Commit it.
3. **Green.** Make the full suite pass. Commit.
4. **Refactor** on green, then repeat from step 2 until the list is empty. Never convert the whole list into tests up front.
5. **Decide** (`write-adr`). A significant technical choice gets an ADR in `docs/adr/`, made from the template, with at least two options and a recommendation.
6. **Verify and hand over** (`finish-work`). Run every check, get an independent review from the `reviewer` agent (DOD-003), then open the PR with the template. In auto mode, merge it once it's ready (see "Working modes").
7. **Answer the review** (`address-review`). When a review lands on the PR, from a person or from a Copilot review the owner asked for, check every finding against the current code. Fix the real ones test-first and push. Reply to each thread with the evidence, and resolve it as addressed or incorrect. For a finding you'd recommend not fixing: in review mode, leave it open with your recommendation, because "won't fix" is the owner's call; in auto mode, decide it and give the reason. Do this again for each re-review.

## Talking to the owner

- Lead with one recommendation and a one-line reason. List options only when the answer depends on his personal preference.
- On first use, explain any term, tool or document he hasn't used himself, in plain words with an example. Refer to documents by path.
- When he answers a batch of questions, restate them with his answers as a table.
- Say in one line what a command does, then run it yourself. Don't hand him commands you can run.
- Describe a button or screen only after confirming it exists (current docs or a screenshot).
- Make cheap improvements now instead of deferring them.
- Ask every question that needs his answer in the chat where he works, never only in a pull request or another document. Don't merge past an unanswered question the pull request depends on.
- Report done only with evidence: commands run, counts, links. Say "not verified" wherever something wasn't.

Details and sources: `docs/standards/communication.md`.

## Git

<!-- rules from docs/standards/git.md: generated by Build-AgentRules.ps1; edit the standard, then regenerate -->
- GIT-001 (must): Pull requests merge into main with a merge commit (no fast-forward); squash and rebase merges are disabled.
- GIT-002 (must): Work in GitHub Flow: each change on a short-lived branch from main, merged into main through a pull request, never pushed to main directly.
- GIT-004 (must): Commit subjects and PR titles are Conventional Commits, with type feat, fix, docs, style, refactor, perf, test, build, ci, chore or revert; ! or BREAKING CHANGE marks a major change. git revert's own 'Revert "<subject>"' form is accepted when the reverted subject is.
- GIT-005 (must): A test-first (red) commit carries the trailer 'TDD: red', and the commit that makes it pass carries 'TDD: green'.
- GIT-006 (must): Nobody force-pushes main or deletes it.
<!-- end rules -->

How:

- One branch per task. Put the `TDD:` trailer in the message's **final paragraph**, together with `Co-Authored-By:`:

  ```text
  test: reject empty titles

  TDD: red
  Co-Authored-By: ...
  ```

- Never skip hooks. GitHub's "main protection" ruleset rejects direct pushes, force-pushes and deletion of `main`, and allows merge commits only. Where the "release tags" ruleset is on, it rejects moving or deleting a `v*` tag (ADR-0097): a wrong release is fixed forward, with the next version.
- Before pushing to a PR's branch or reporting on a PR, check that it's still open (`gh pr view <n> --json state`). The owner may merge on his own schedule. If it's merged, put new commits on a fresh branch and open a new PR.

## Agent rules

How an agent behaves here, whatever the app (ADR-0103); they apply from the start, with no onboarding question.

<!-- rules from docs/standards/agent-rules.md: generated by Build-AgentRules.ps1; edit the standard, then regenerate -->
- SEC-003 (must): Agents ask the developer before something destructive (deleting anything on GitHub or unmerged work, force-pushing or rewriting history), and before spending money or touching cloud resources, making anything public, changing main's protection (its ruleset, branch protection or merge settings), removing or weakening a secret scan, or installing software; a change to the hard limits (these asks, and how secrets and releases are guarded) merges only on the developer's yes for that PR; and agents never merge a release PR or publish a release: releases are the developer's.
- GIT-003 (must): Agents merge a PR only as the working mode allows: in auto mode an agent merges its own once it is ready; in review mode, only when the developer says so for that PR. Agents never merge a release PR, and a change to the hard limits merges only on the developer's yes for that PR.
- DOD-005 (must): Every review finding on a PR is analyzed and addressed, and its conversation resolved with the right status: Addressed, Won't Fix or Incorrect.
- COM-007 (must): Ask the developer every question that needs their answer in the chat where they work, never only in a pull request or another document.
- ARC-025 (must): Never drop an option that costs money: show the free and the paid options, each paid one with its estimated price.
- STY-025 (must): No file is marked as generated code (a generated name or an <auto-generated> comment) that a tool didn't write into source, though EF Core's migrations, in a Migrations folder, may carry the marker and #nullable disable, and a .resx file's designer the marker.
- SEC-026 (must): Beyond SEC-003's asks, agents ask the developer, in both modes, before creating an app repo, removing or weakening a required CI check, turning off Dependabot alerts or security updates, adding a connector (MCP server), switching the working mode, or doing anything else that can't be undone; and in review mode, also before adding a dependency, changing CI or other repo settings, or acting outside the repo.
- GIT-008 (should): The developer's yes for a pull request that changes the hard limits holds while that pull request's own change to them stays as they saw it.
- DOD-002 (must): Report done only with evidence (commands run, counts, links), and state "not verified" wherever something wasn't.
- DOD-012 (must): A failed test of a should rule, which has no reasoned-exception label, is fixed, never skipped to hide it (ADR-0090 decision 13).
- DOD-010 (must): Every review finding on a PR is answered with evidence, and one left unfixed is resolved as won't fix only with the developer's OK in review mode, or with the agent's reason in the reply in auto mode.
- DOD-011 (must): A PR whose description a bot writes, such as Dependabot's, keeps that description. In either mode, before the PR is merged, the agent handling it posts the template's sections as a PR comment: 'What and why'; 'Red → green evidence' for any behavior change an agent added, one row per test-list item (a bot's own commits need none); 'Checks run', with code review's findings and how each was answered; 'For the owner'; and 'Not verified'. The comment names the head commit its counts come from, which must be the commit the PR is merged at: when the head moves, as it does when a lock-file refresh pushes or Dependabot rebases, the agent posts a new one. That comment stands in for the complete description a merge needs, whoever merges the PR.
- CRF-022 (must): A safety net that stays (a retry, a guard for a case that shouldn't happen, a suppressed warning) is labelled as one where it lives, with the reason it's needed.
- CRF-023 (must): A design known to be worse is never shipped as good enough without saying so: the PR names the better design and why it waits, and plans it (a scorecard gap, or a follow-up PR or session).
- COM-005 (must): Point to a button, setting or screen only after confirming it exists (current docs or a screenshot); otherwise say you're not sure, do the step yourself, or say how to check.
- COM-009 (must): Never merge past an unanswered question the pull request depends on.
<!-- end rules -->

## Always ask

In both modes, ask the owner first before you:
- use anything that costs money, or touch cloud resources;
- delete anything on GitHub, or work that isn't merged; force-push or rewrite history;
- create a new app repo (`New-KitApp`), or make anything public;
- change a ruleset, branch protection or the repo's merge settings, turn off Dependabot alerts or security updates, or remove or weaken a required CI check or a secret scan;
- add a connector (MCP server);
- install software on the owner's machine;
- switch the working mode, or merge a change to the hard limits (see "Working modes": on his yes, you merge it);
- do anything else that can't be undone.

No Claude Code permission rule prompts for these since ADR-0102. GitHub's rulesets block force-pushing or deleting `main` and moving or deleting a release tag, and the secret scans catch a pushed secret; the rest rests on this list.

Never merge a release PR or publish a release, in either mode: releases are the owner's (see "Working modes").

Never read, print or store secrets. Sign-in is always the owner's step.

## Also ask in review mode

In review mode, also ask the owner first before you:
- add a dependency (a package in `Directory.Packages.props`, a PowerShell module, a GitHub Action);
- change CI or other repo settings;
- act outside this repo.

**When a permission rule or prompt blocks something legitimate, stop and tell the owner.** Don't rephrase the command, move it into a script or split it up to get past the rule (ADR-0026). The rule may be wrong, but changing it is the owner's call.

## Commands

| What | Command |
|---|---|
| Check this machine's toolchain | `./tools/Initialize-DevMachine.ps1` |
| Show the working mode; switch it (the owner's call) | `./tools/Set-AgentMode.ps1`, with `-Mode Review` or `-Mode Auto` |
| All script tests (Pester 6), always in a child `pwsh -NoProfile`, never by `Invoke-Pester` in a session you keep using (ADR-0092); `-Path` or `-FullNameFilter` narrows the run | `./tools/Invoke-KitTests.ps1` |
| Every rule has a source and an enforcement; every authority rule cites pages only and quotes each with its URL and date, and every rule names its scope, core or app types from `app-types.yml` (ADR-0084) | `./tools/Test-RuleSources.ps1` |
| Every stored quote is still on its page (ADR-0083): weekly and on rule PRs in `.github/workflows/rule-quotes.yml`, not required; it reads the live pages | `./tools/Test-RuleQuotes.ps1` |
| Every rule in force has a quality area, and the scorecard's table is current; `-Update` rewrites the table after a rule or area changes | `./tools/Test-Scorecard.ps1` |
| Every ADR has its required sections | `./tools/Test-AdrSections.ps1` |
| The kit's architecture diagram is there (ARC-021) | `./tools/Test-ArchitectureDiagram.ps1` |
| List the solution's MAUI and desktop (UI) projects, which CI builds on Windows and macOS and the coverage gate exempts (ARC-010) | `./tools/Get-UiProject.ps1 -Solution dotnet-agent-kit.slnx` |
| Regenerate agent rule files after editing a standard or this file | `./tools/Build-AgentRules.ps1` |
| Check generated files are current | `./tools/Build-AgentRules.ps1 -Check` |
| Every source the rules cite is classed by its publisher in `docs/authorities.yml`, every `authority` rule cites a page from an authority or a tool's own vendor, and `docs/authorities.md` is current; every stored quote's work has its license there too, and `THIRD-PARTY-NOTICES.md`'s quotes block is current (ADR-0094); without `-Check` it rewrites both (ADR-0073) | `./tools/Build-AuthoritiesPage.ps1 -Check` |
| PR title and commit subjects are Conventional Commits | `./tools/Test-ConventionalTitle.ps1 -Range origin/main..HEAD` |
| Every red commit is made green | `./tools/Test-RedGreenOrder.ps1 -Range origin/main..HEAD` |
| No deprecated NuGet packages | `./tools/Test-DeprecatedPackages.ps1 -Path dotnet-agent-kit.slnx` |
| Every C# project in the solution holds code of its own, and none keeps the class library template's empty `Class1` (ARC-009) | `./tools/Test-EmptyProjects.ps1 -Solution dotnet-agent-kit.slnx` |
| Every production project has the test projects its part needs in TST-003's test matrix, read from its name (ADR-0099) | `./tools/Test-TestMatrix.ps1 -Solution dotnet-agent-kit.slnx` |
| Every locked package's license, from its `.nuspec`, is one `tools/package-licenses.json` (or a repo's `.config/package-licenses.json`) allows (proposal SEC-005, ADR-0079); restore first | `./tools/Test-PackageLicenses.ps1 -Solution dotnet-agent-kit.slnx` |
| `nuget.config` trusts exactly the repository certificates nuget.org's service index announces (proposal SUP-012, ADR-0066): daily in `.github/workflows/nuget-trust.yml`, which opens an issue when they differ | `./tools/Test-NuGetTrustedSigners.ps1 -ConfigPath nuget.config` |
| Nesting, statements per member, file length, members per type, public types per file and LCOM4 within CRF-011's limits (a should, so they warn), no `#nullable` outside EF Core's migration files (STY-013, a should, so it warns), and STY-024's label on each `!` outside a test project (STY-005) and STY-025's ban on a generated marker outside EF Core's migration files or a `.resx` designer (both must, so they fail) | `./tools/Test-CodeShape.ps1 -Solution dotnet-agent-kit.slnx` |
| No duplicate code (CRF-003): in CI; locally only with Java and PMD, which are the owner's to install | CI: the "Duplicate code" step of `dotnet-ci.reusable.yml`. Locally: `./tools/Test-Duplication.ps1 -Solution dotnet-agent-kit.slnx -Pmd <PMD folder>/bin/pmd` (`pmd.bat` on Windows) |
| List a PR's open review findings; reply; resolve a thread | `Import-Module ./tools/KitReview.psm1`, then `Get-OpenFinding`, `Resolve-ReviewFinding`, `Add-ReviewReply` (see the `address-review` skill) |
| Wait for a PR's CI after a push, or for a Copilot review the owner asked for (`finish-work` step 4) | `Import-Module ./tools/KitReview.psm1`, then `Wait-PullRequest -Repository <owner/repo> -Number <pr> -For Checks` (or `-For Review`), in the foreground, with its default time-out (`finish-work` step 4, "Wait cheaply"); it costs no model call while it polls. It returns `Reviewed`, `ReviewFailed` (Copilot posted a reason, not a review), `ChecksPassed`, `ChecksFailed`, `HeadMoved`, `Merged`, `Closed` or `TimedOut`, with a message. `ChecksFailed` comes as soon as a failure is final (no run still going can replace it), even while other checks still run; to wait for the rest, pass its `FailedChecks` as `-KnownFailures`, on every later wait for that commit |
| Build | `dotnet build` |
| .NET tests with coverage, then the coverage gate (TST-004) | Delete `TestResults` first (the gate merges every report it finds), then `dotnet test --coverage --coverage-output-format cobertura --results-directory TestResults` and `./tools/Test-CoverageGate.ps1 -Path TestResults -Solution dotnet-agent-kit.slnx`. On Windows, run it from a clone in a short folder, such as `C:\src\<repo>`: from a deep one, the coverage collector can drop the browser tests' project and the gate fails the web project (docs/standards/testing.md, "Browser and accessibility tests") |
| Judge a test run's failures by the rules their tests name (ADR-0090 decision 13): a failed test whose `Rule` traits name only `should` rules is a warning, any other failure fails; CI runs it after the tests | `dotnet test --coverage --coverage-output-format cobertura --results-directory TestResults --results-directory-layout per-module --report-xunit-xml -- --ignore-exit-code 2`, then `./tools/Test-TestReport.ps1 -Path TestResults` |
| CI's format check, which leaves out the diagnostics that stay warnings (ADR-0090 decision 13); restore first | `./tools/Invoke-FormatCheck.ps1 -Path dotnet-agent-kit.slnx` |
| Browser and accessibility tests (Playwright, axe) run in that `dotnet test`; they need the Chromium build the Microsoft.Playwright version pins, and the web UI fixture's container test needs Docker running (GAP-047). Installing it is the owner's step ("Always ask"); CI runs them inside the Playwright image `.config/playwright/Dockerfile` pins, whose version must match Microsoft.Playwright's (`tools/Invoke-WithPlaywrightImage.ps1`, ADR-0061) | After a Debug build: `pwsh fixtures/WebUi/tests/Kit.WebUi.E2E.Tests/bin/Debug/net11.0/playwright.ps1 install chromium` |
| Mutation score (TST-004, ADR-0039): nightly in CI; optional locally | CI: `.github/workflows/mutation.yml`; read the `mutation-report` artifact of a failed run. Locally: `dotnet tool restore` installs the pinned Stryker (installing is the owner's call), then `dotnet tool run dotnet-stryker --config-file .config/stryker-config.json --solution dotnet-agent-kit.slnx`, and `./tools/Test-MutationReport.ps1 -Path <its mutation-report.json>` |
| Benchmarks within their budget (TST-009, ADR-0062): in CI in `.github/workflows/performance.yml`, not required; locally after a BenchmarkDotNet run with `--exporters json` | `dotnet run --project sample/tests/Bookmarks.Benchmarks --configuration Release -- --filter '*' --exporters json`, then `./tools/Test-BenchmarkBudget.ps1 -Path BenchmarkDotNet.Artifacts/results -Budget sample/tests/Bookmarks.Benchmarks/benchmark-budget.json` |
| A Locust load test within its budget (TST-009, ADR-0062): in CI in `.github/workflows/performance.yml`, not required; locally after a Locust run with `--csv`, if you have Locust | `./tools/Test-LoadBudget.ps1 -Path <the --csv prefix> -Budget sample/tests/load/load-budget.json` |
| Export a fresh app of one app type with its probe, as CI's fresh-app jobs do (ADR-0095); no GitHub repo | `./tools/New-FreshApp.ps1 -Type web-api -Destination <empty folder>` (or `-Type blazor`); maui waits for GAP-028 |
| Break code on purpose and see whether a test notices; it edits the file in place, so run the fresh clone's own copy, from inside it (probe a change in yours); to probe `Invoke-KitTests.ps1`, which judges every mutant, run another clone's copy | `./tools/Invoke-Mutant.ps1 -Path <file> -TestPath <Pester file> -Mutant @{ Name = '...'; Find = '<exact text>'; Replace = '<new text>' }`: each mutant is Killed, Survived, NotFound, Ambiguous or Error (the tests fail or run nothing on the unchanged file, or run nothing with the mutant), and the file is restored byte for byte. Put any other file back with `git restore -- <path>`, never by writing saved text to a path held in a variable |
| Move the curated .NET skills to a newer dotnet/skills commit (ADR-0042) | `./tools/Update-DotnetSkills.ps1` (upstream `main`), or `-Commit <sha>`; then read the diff and follow `docs/dotnet-skills.md`. The script tests check the copies match the pinned commit |

CI (`.github/workflows/ci.yml`) runs all of these on every pull request, plus a gitleaks secret scan. The "main protection" ruleset requires them to pass. A check that judges an app's code (`Test-CodeShape`, `Test-EmptyProjects`, `Test-TestMatrix`, `Test-SafeMigrations`, `Test-Runbook`, and `Get-UiProject`'s reference check) reads each finding's rule strength from `tools/rule-strength.json`: a `should` rule's finding is a warning annotation on the PR and doesn't fail the check, while a `must` rule's does, and a rule the app's `docs/app-profile.md` rules out (its scope doesn't name the app's types, or its `when` names a condition the profile answers `no`) is skipped with a notice (ADR-0089, ADR-0090). The build, the tests and the SBOM do the same (ADR-0090 decision 13): a diagnostic only `should` rules list is a build warning (`Directory.Build.props`, and `tools/Invoke-FormatCheck.ps1` in the format check), a failed test whose `Rule` traits or Pester tags name only `should` rules is a warning (`tools/Test-TestReport.ps1`, `tools/Invoke-KitTests.ps1`), and so is a failed SBOM step while SUP-009 is a should. Mutation testing runs nightly instead, and on every pull request that changes more than docs (and the agent files generated from them), the PR template, release files, agent or editor config, git hooks, spikes, templates or Pester tests; it isn't a required check. The performance tests (`.github/workflows/performance.yml`: the sample's benchmarks and its load test, each against its budget) run nightly and on every pull request; they aren't a required check either, and a red run is a finding to answer before merging (ADR-0062). OpenSSF Scorecard (`.github/workflows/scorecard.yml`) runs on every push to `main` and weekly, not on pull requests. The secret scan (`.github/workflows/secret-scan.yml`) runs the same gitleaks scan on every push to a branch other than `main` and every tag push, because a secret is exposed once it's pushed (ADR-0024); it isn't a required check, and a red run means the secret is already exposed, so tell the owner to rotate it, since rewriting the branch doesn't take it back. The nuget.org certificate check (`.github/workflows/nuget-trust.yml`) runs daily, and on pull requests only when they change it or `nuget.config`. The rule quote check (`.github/workflows/rule-quotes.yml`) runs weekly, and on pull requests that change `docs/standards/`; it isn't a required check. The fresh-app jobs in `ci.yml` (ADR-0095) export a fresh web-api app and a fresh blazor app with `tools/New-FreshApp.ps1`, each with the kit's own reference app of its type as its probe, and run an app's three required checks on each through the shared workflows; they aren't in the ruleset (making them required is the owner's call), but treat a red one like a red required check: don't merge, and fix the kit or the probe first.

The commit-msg hook in `.githooks/` rejects a commit whose subject isn't a Conventional Commit, because only a history rewrite can fix one later (ADR-0027). `./tools/Initialize-DevMachine.ps1` reports whether it's on for this clone. If the hook rejects a commit, fix the subject; never skip the hook.

`./tools/New-KitApp.ps1 -Name <Name> -Intake <answers.json>` creates a new app repo on GitHub (README, "Start a new app"; ADR-0033). The `new-app` skill asks the owner the intake cards and writes the answers file, which becomes the app's `docs/app-profile.md` (ADR-0058). Each new repo is the owner's call, so run it only when he names the repo, and run it with `-WhatIf` first.

Scripts target PowerShell 7.6 or later (`pwsh`), the current LTS (ADR-0040). Every script and check gets Pester tests, written first.

## Where things are

| Path | What |
|---|---|
| `docs/standards/` | One file per topic or framework. Rules sit in YAML front matter with `id`, `statement`, `layer`, `basis` (authority, preference or agent; ADR-0103), `status` (accepted or retired), `strength` (must, should or consider; ADR-0090), `sources`, `quotes` (the page's own words, for an authority rule; ADR-0082), `ratified` (the owner's move of a kit rule to must, or who accepted an authority rule before ADR-0090; `ADR-0090` marks a rule carried over with its origin not yet traced, decision 9), `when` (the conditions from `conditions.yml` the rule holds under, such as `has-sign-in`; or `unconditional`, why a condition its quote names isn't one), `scope` (`core`, or app types from `app-types.yml`: `web-api`, `blazor`, `maui`; ADR-0084) and `enforcement` (parts, each a gate or advisory, in the kit, apps or both; ADR-0063). An authority rule says only what its quotes say, at their strength; anything the kit or the owner adds is its own preference rule. The `source-a-rule` skill writes one |
| `docs/inventory/` | Every Microsoft Learn page in each docs set's table of contents, checked for guidance, with each candidate page's verdict: the source list for the rulesets (the `discover-guidance` skill) |
| `docs/adr/` | Decisions. ADR numbers match the brief's decision numbers (D8 is ADR-0008) |
| `docs/authorities.md` | Every source the rules cite, by publisher and kind (authority, tool or project page, practitioner), generated from the rules' sources and `docs/authorities.yml` (ADR-0073) |
| `docs/quality/scorecard.md` | What a "perfect" .NET app is, area by area; the rules that cover each area and its open gaps (ADR-0034). A new rule names its area here |
| `docs/corrections-log.md` | Every owner correction and what it became |
| `docs/architecture/modules.md` | A Mermaid diagram of the kit's parts and the sample's layers (ARC-021, and proposal ARC-013 for the same-PR update); update it with any change that adds a part or a dependency |
| `.claude/skills/` | The workflow skills, read by Claude Code, Visual Studio and VS Code. Some are curated .NET skills, copied unchanged from Microsoft's dotnet/skills at one pinned commit (`docs/dotnet-skills.md`, ADR-0042): never edit those copies, and where one disagrees with a kit rule, the kit rule wins |
| `.claude/agents/reviewer.md`, `docs/code-review.md` | The independent reviewer, and what it checks on every branch; `Build-AgentRules.ps1` also generates `.github/instructions/code-review.instructions.md` from the checklist, for a Copilot review the owner asks for (ADR-0067) |
| `tools/` | PowerShell 7 scripts, with tests in `tools/tests/` |
| `fixtures/WebUi/` | A minimal Blazor app and its Playwright and axe tests, which prove the shared CI's browser tests in the kit's own CI (ADR-0061); apps don't get it |

**Generated files, don't edit:** `.github/copilot-instructions.md`; every file in `.claude/rules/` and `.github/instructions/` whose first line says "Generated by Build-AgentRules.ps1"; the rule blocks in this file and `templates/app/AGENTS.md`, between `<!-- rules from docs/standards/... -->` and `<!-- end rules -->`; the ruleset blocks in `docs/adr/` 0085 to 0088, between `<!-- ruleset: ` and `<!-- end ruleset -->`; and `tools/rule-strength.json`, every rule's strength, scope and `when` (ADR-0090). Change the source (`docs/standards/` or this file), run `./tools/Build-AgentRules.ps1`, and commit both. Hand-written files in those folders are left alone. The same goes for the block in `docs/authorities.md` between `<!-- sources from docs/standards` and `<!-- end sources -->`: its sources are `docs/standards/` and `docs/authorities.yml`, and `./tools/Build-AuthoritiesPage.ps1` rebuilds it.

## Done means

<!-- rules from docs/standards/definition-of-done.md: generated by Build-AgentRules.ps1; edit the standard, then regenerate -->
- DOD-001 (must): Before a pull request is done, every build warning, including a should rule's finding that CI shows as a warning, is fixed or labelled where it lives as a reasoned exception, and nothing reaches main with a failing required check.
- DOD-003 (must): Before a branch's pull request opens, and again after each round of fixes, an independent read-only reviewer agent that hasn't seen the work (.claude/agents/reviewer.md) reviews the branch against docs/code-review.md; the implementing agent answers each finding (DOD-005); reviews end at the first round with nothing blocking or should-fix, or after the third round, when the developer decides each finding still open.
- DOD-007 (must): Before a pull request is done, every CI gate passes, beyond the checks the ruleset requires, and docs and ADRs are updated in the same PR.
- DOD-008 (should): The reviewer agent (DOD-003) reviews against the kit's rule files too, reviews a PR a bot opens before it merges, and ranks each finding Blocking, Should fix or Consider.
- DOD-009 (should): Every PR uses the PR template (.github/pull_request_template.md), including the red-to-green evidence table; a PR whose description a bot writes carries the evidence as DOD-011 says.
<!-- end rules -->

The checks are the ones in "Commands", and the PR template is `.github/pull_request_template.md`.
