---
topic: agent-rules
rules:
  - id: SEC-003
    statement: "Agents ask the developer before something destructive (deleting anything on GitHub or unmerged work, force-pushing or rewriting history), and before spending money or touching cloud resources, making anything public, changing main's protection (its ruleset, branch protection or merge settings), removing or weakening a secret scan, or installing software; a change to the hard limits (these asks, and how secrets and releases are guarded) merges only on the developer's yes for that PR; and agents never merge a release PR or publish a release: releases are the developer's."
    why: "The owner asked agents to police their own commands and \"only ask me before something destructive and/or for releases\" (2026-11-11), and wishes \"to maintain control of releases\" (2026-11-08); on 2026-11-29 he picked, as a question of its own, that only changes touching the floor (secrets, main protection, releases, money, cloud, deletions, installs) need his yes, and then added making a repo public. The rest of the old list, the asks before creating an app repo, removing or weakening a required CI check, turning off Dependabot alerts or security updates, adding a connector, switching the working mode or doing anything else that can't be undone, and review mode's extra asks, were an agent's and moved to SEC-026 (a proposal until the owner adopted it on 2026-11-30, ADR-0103), retired 2026-11-29 by his policy (ADR-0090 decision 17); their prompts in .claude/settings.json went when the owner removed every permission rule and the command guard on 2026-11-30 (ADR-0102)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "ask before something destructive: deleting anything on GitHub or unmerged work, force-pushing or rewriting history"
        by: owner
        words: "I'm gonna click \"Always allow\", but I'd prefer it if you'd police your own commands and only ask me before something destructive and/or for releases."
        said: "2026-11-11, kit session 90a76337"
      - part: "ask before spending money or touching cloud resources"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, his pick, from three options, of the one whose floor (secrets, main protection, releases, money, cloud, deletions, installs) only he can loosen"
      - part: "ask before making anything public, and a change to that ask needs his yes"
        by: agent
        words: "Yes, add it (Recommended)"
        approved: "2026-11-29, kit session 90a76337, his answer to a question of its own: should changing the rules that ask before making a repo public also need his yes"
      - part: "ask before changing main's protection: its ruleset, branch protection or merge settings"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick, whose floor names main protection"
      - part: "ask before removing or weakening a secret scan"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick, whose floor names secrets"
      - part: "ask before installing software"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick, whose floor names installs, and his 'Yes, build 1-6 (Recommended)' to settings fixes under which every install still asks"
      - part: "a change to these asks, or to how secrets or releases are guarded, merges only on the owner's yes for that PR"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick ('Your yes only for changes that touch the floor'), with visibility added by his 'Yes, add it (Recommended)'"
      - part: "agents never merge a release PR"
        by: owner
        words: "I do wish for you to not automatically complete/merge release PRs. I wish to maintain control of releases."
        said: "2026-11-08, kit session 90a76337"
      - part: "agents never publish a release: releases are the owner's"
        by: owner
        words: "I wish to maintain control of releases."
        said: "2026-11-08, kit session 90a76337"
    sources: ["owner, 2026-11-08", "owner, 2026-11-11", "owner, 2026-11-29", "ADR-0035", "ADR-0100"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "github: the main protection ruleset, with no bypass, rejects force-pushing or deleting main, and the release tags ruleset, where it is on, rejects moving or deleting a v* tag (ADR-0026, ADR-0097); Claude Code's settings hold no permission rules since ADR-0102, so no prompt backs the other asks"
      - kind: advisory
        in: [kit, app]
        how: "the rest: agents follow AGENTS.md's \"Always ask\" (ADR-0035, ADR-0102); review mode adds asks before merging, repo-settings edits, packages and build or CI edits, in .claude/settings.local.json through Set-AgentMode.ps1; finish-work refuses to merge a PR on a release-please-- branch"
    paths: ["**"]
  - id: GIT-003
    statement: "Agents merge a PR only as the working mode allows: in auto mode an agent merges its own once it is ready; in review mode, only when the developer says so for that PR. Agents never merge a release PR, and a change to the hard limits merges only on the developer's yes for that PR."
    why: "The owner asked for auto mode by default, where the agent merges its own PRs, with an easy way back to review mode, and kept releases his (ADR-0035); he then chose to keep his yes only for changes to the hard limits (\"Yes only for the floor (Recommended)\", 2026-11-29), and to count the asks before making a repo public among them (\"Yes, add it (Recommended)\"). That nobody force-pushes or deletes main is GIT-006, which he adopted on 2026-11-30, and that his yes holds while the PR's own change to the hard limits stays as he saw it (ADR-0100) is GIT-008 (a proposal until the owner adopted it on 2026-11-30, ADR-0103), both moved out of this rule on 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: agent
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
  - id: DOD-005
    statement: "Every review finding on a PR is analyzed and addressed, and its conversation resolved with the right status: Addressed, Won't Fix or Incorrect."
    why: "The owner asked agents to analyze and address each of Copilot's findings and resolve each conversation with its status, on every PR (2026-11-03), and to react to reviews on their own, now and in the future (2026-11-04); the kit applies it to every review, so it holds where the app has one: a reviewer agent's, GitHub Copilot's PR review or a person's (has-code-review; owner, 2026-11-30, ADR-0103). The rest moved: answering each finding with evidence, and won't fix by mode, are DOD-010 (a proposal until the owner adopted it on 2026-11-30, ADR-0103), retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Every review finding on a PR is analyzed and addressed, and its conversation resolved as Addressed, Won't Fix or Incorrect, on every PR"
        by: owner
        words: "PR 5 has comments made by Copilot (\"Changes recommended\"). Please review them, analyze each of each of Copilot's findings. Address each one and (once you've either fixed or otherwise completed) resolve each conversation with the appropriate resolution status (Addressed, Won't Fix or Incorrect). I'd like you to do this with every PR"
        said: "2026-11-03, kit session 90a76337"
      - part: "Agents do it on their own, now and in the future"
        by: owner
        words: "I expected you to react to those automatically (like you've done before). You didn't. Please do (now and in the future)"
        said: "2026-11-04, kit session 90a76337"
    sources: ["owner, 2026-11-03", "owner, 2026-11-04", "owner, 2026-11-30", "ADR-0103"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ruleset: main protection requires review conversations resolved before merging (since 2026-11-09)"
      - kind: gate
        in: [app]
        how: "ruleset: every app New-KitApp creates gets the same rule (on GitHub Free, available on public apps; enforcement there not yet verified, ADR-0033)"
    scope: core
    when: [has-code-review]
    paths: ["**"]
  - id: COM-007
    statement: "Ask the developer every question that needs their answer in the chat where they work, never only in a pull request or another document."
    why: "Questions asked only in pull request descriptions went unseen, and one pull request merged before the owner could answer them; he asked for every question in the chat too, from now on (owner, 2026-11-09). The merge hold an agent added, never merging past an unanswered question the pull request depends on, moved to COM-009 (a proposal until the owner adopted it on 2026-11-30, ADR-0103), retired 2026-11-29 by his policy (ADR-0090 decision 17)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Ask every question that needs his answer in the chat, never only in a pull request or another document"
        by: owner
        words: "It would be helpful for me if you would ask me these questions in this Claude (Code) interface instead of asking the questions in the PR contents only... Can we make sure that you ask questions here too (from now on)?"
        said: "2026-11-09, kit session 90a76337"
    sources: ["owner, 2026-11-09"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; finish-work steps 4 and 5 ask in the chat"
    scope: core
    paths: ["**"]
  - id: ARC-025
    statement: "Never drop an option that costs money: show the free and the paid options, each paid one with its estimated price."
    why: "The owner's words: don't exclude options that cost money, and communicate which are free and which cost money (2026-11-11); give an estimate for what requires payment (2026-11-12). It's how an agent presents choices, so the owner sorted it as an agent rule, split out of ARC-012, which keeps recommending the industry-standard option (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "An option that costs money is always offered, never dropped, with the free and the paid options told apart"
        by: owner
        words: "How much money? I don't want to completely exclude options that cost money. We should still offer them as an option to a kit user. Just somehow communicate free options and options that cost money."
        said: "2026-11-11, kit session 90a76337"
      - part: "A paid option comes with its estimated price"
        by: owner
        words: "Should we default to the \"best\" option (whatever you've established as being what Microsoft recommends and/or the industry-standard)? ... I'm wondering if we should go that route and just say if something requires payment of some kind (and provide an estimate). ... Offer a free and a paid version (and provide estimated costs?"
        said: "2026-11-12, kit session 90a76337"
    sources: ["owner, 2026-11-11", "owner, 2026-11-12", "ADR-0058", "ADR-0103"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "check: tools/tests/KitIntake.Tests.ps1 (tagged TST-007 and ARC-025) fails when a tool or priced option in templates/app-intake.json has no Free, Free tier or Paid label, or a paid one has no price; the same test also checks each price's source and date and that every default is Free, which ARC-024 proposes"
      - kind: advisory
        in: [kit, app]
        how: "showing the free and the paid options, each paid one with its estimated price, is the plan's: the plan-checklist skill's Cost heading points here, and start-work's plan review checks it"
    scope: core
    paths: ["**"]
  - id: STY-025
    statement: "No file is marked as generated code (a generated name or an <auto-generated> comment) that a tool didn't write into source, though EF Core's migrations, in a Migrations folder, may carry the marker and #nullable disable, and a .resx file's designer the marker."
    why: "The compiler treats a file marked as generated as nullable-disabled while its analyzers, the code shape check and the coverage gate skip it, so a marker on a hand-written file takes it out of all of them unseen; EF Core writes #nullable disable into every migration it generates. An agent wrote it (PR 97, 2026-11-16); the owner adopted it as an agent rule on 2026-11-30, split out of STY-005 (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "No file is marked as generated code that a tool didn't write into source"
        by: agent
        words: "3 and 4 are acceptable for sure- as 'agent rules'"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
      - part: "EF Core's migrations may carry the marker and #nullable disable, and a .resx designer the marker"
        by: agent
        words: "3 and 4 are acceptable for sure- as 'agent rules'"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-16", "owner, 2026-11-30", "ADR-0103"]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: tools/Test-CodeShape.ps1, in dotnet-ci.reusable.yml's code shape step, reports a file marked generated that is neither one of EF Core's migration files (<timestamp>_<Name>.cs, its Designer file and the model snapshot, in a Migrations folder) nor a .resx file's designer as error STY025; Kit.CodeShape.Tests and tools/tests/Test-CodeShape.Tests.ps1 cover it"
    scope: core
    paths: ["**/*.cs"]
  - id: SEC-026
    statement: "Beyond SEC-003's asks, agents ask the developer, in both modes, before creating an app repo, removing or weakening a required CI check, turning off Dependabot alerts or security updates, adding a connector (MCP server), switching the working mode, or doing anything else that can't be undone; and in review mode, also before adding a dependency, changing CI or other repo settings, or acting outside the repo."
    why: "These asks were in SEC-003's old list, which agents wrote; the trace of 2026-11-29 found no words of the owner adopting them one by one (his 'Yes, set it up' of 2026-11-08 answered a whole table, and merging a PR approves the PR), so under his policy they're a proposal (ADR-0090 decision 17). What he did state, the destructive steps, money, cloud, visibility, main's protection, secret scans, installs and releases, stays in SEC-003. Their prompts in .claude/settings.json and the command guard went when the owner removed every permission rule and the guard on 2026-11-30 (ADR-0102). The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "ask before creating an app repo"
        by: agent
        proposed: "2026-11-08, kit session 90a76337, the agent's table of what it would still ask first"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "ask before removing or weakening a required CI check"
        by: agent
        proposed: "2026-11-08, PR 19 (ADR-0035), narrowed to a required check in PR 160 (ADR-0100)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "ask before turning off Dependabot alerts or security updates"
        by: agent
        proposed: "2026-11-10, PR 33"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "ask before adding a connector (MCP server)"
        by: agent
        proposed: "2026-11-01, the kit's brief (section 5, ADR-0017), which PR 2 brought in"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "ask before switching the working mode"
        by: agent
        proposed: "2026-11-08, PR 19 (ADR-0035)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "ask before doing anything else that can't be undone, in both modes"
        by: agent
        proposed: "2026-11-01, the kit's brief (section 6.6), which PR 2 brought in"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "in review mode, also ask before adding a dependency, changing CI or other repo settings, or acting outside the repo"
        by: agent
        proposed: "2026-11-01, the kit's brief (section 6.6), which PR 2 brought in"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0032", "ADR-0035", "ADR-0100", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: gate
        in: [kit]
        how: "check: tools/tests/RuleDrift.Tests.ps1 fails when AGENTS.md's \"Always ask\" and \"Also ask in review mode\" lists and README's drift from SEC-003 and SEC-026"
      - kind: advisory
        in: [kit, app]
        how: "agents follow AGENTS.md's \"Always ask\" and \"Also ask in review mode\"; review mode adds asks in .claude/settings.local.json through Set-AgentMode.ps1"
    scope: core
    paths: ["**"]
  - id: GIT-008
    statement: "The developer's yes for a pull request that changes the hard limits holds while that pull request's own change to them stays as they saw it."
    why: "ADR-0100's mechanics, which `finish-work` step 5 applies. The owner chose to keep his yes for changes to the hard limits (GIT-003), but the option he picked didn't say when a yes lapses, and approving PR 160 isn't adopting a rule. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: should
    origin:
      - part: "The owner's yes for a change to the hard limits holds while the pull request's own change to them stays as he saw it"
        by: agent
        proposed: "2026-11-28, ADR-0100 (PR 160)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0100", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "finish-work step 5 records the yes on the PR with the hard limits' parts it covers, and compares them again before the merge"
    scope: core
    paths: ["**"]
  - id: DOD-002
    statement: "Report done only with evidence (commands run, counts, links), and state \"not verified\" wherever something wasn't."
    why: "Done was reported before it was verified at least three times. An agent wrote this into the brief's workflow (section 6.3 step 5); the owner approved it only with the brief and PR 2, and his related words are one-off questions that state no rule. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Report done only with evidence (commands run, counts, links)"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3 step 5, commit 091c16e0)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "State \"not verified\" wherever something wasn't"
        by: agent
        proposed: "2026-11-01, the kit brief (section 6.3, commit 091c16e0)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "finish-work step 6 reports with evidence, and the PR template's Not verified section; code review checks the evidence"
    scope: core
    paths: ["**"]
  - id: DOD-012
    statement: "A failed test of a should rule, which has no reasoned-exception label, is fixed, never skipped to hide it (ADR-0090 decision 13)."
    why: "Agents' additions to the definition of done the owner chose (DOD-001): the brief's every CI gate and docs in the same PR, accepted only in a blanket answer (2026-11-09), and never skipping a failed should-rule test, which his answer that such tests warn didn't present; so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "A failed test of a should rule is fixed, never skipped to hide it"
        by: agent
        proposed: "2026-11-28, commit bd34e32a"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0090", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review rejects a skipped or quarantined test that hides a should rule's failure; tools/Test-TestReport.ps1 and Invoke-KitTests.ps1 report it as a warning, so it stays visible"
    scope: core
    paths: ["**"]
  - id: DOD-010
    statement: "Every review finding on a PR is answered with evidence, and one left unfixed is resolved as won't fix only with the developer's OK in review mode, or with the agent's reason in the reply in auto mode."
    why: "Agents' additions to the review answers the owner asked for (DOD-005): the evidence (ADR-0028) and won't fix split by working mode (ADR-0035) were approved only with PRs 6 and 19, so under his policy (2026-11-29, ADR-0090 decision 17) they're a proposal until he adopts or drops them. tools/KitReview.psm1 still refuses won't fix without -OwnerApproved. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Each finding is answered with evidence"
        by: agent
        proposed: "2026-11-03, commit b8a3aaf3 (ADR-0028)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "Won't fix by mode: in review mode only with the owner's OK, in auto mode with the agent's reason in the reply"
        by: agent
        proposed: "2026-11-08, PR 19 (ADR-0035)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0028", "ADR-0035", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the address-review skill; tools/KitReview.psm1's Resolve-ReviewFinding refuses Won't fix without -OwnerApproved in review mode"
    scope: core
    paths: ["**"]
  - id: DOD-011
    statement: "A PR whose description a bot writes, such as Dependabot's, keeps that description. In either mode, before the PR is merged, the agent handling it posts the template's sections as a PR comment: 'What and why'; 'Red → green evidence' for any behavior change an agent added, one row per test-list item (a bot's own commits need none); 'Checks run', with code review's findings and how each was answered; 'For the owner'; and 'Not verified'. The comment names the head commit its counts come from, which must be the commit the PR is merged at: when the head moves, as it does when a lock-file refresh pushes or Dependabot rebases, the agent posts a new one. That comment stands in for the complete description a merge needs, whoever merges the PR."
    why: "Dependabot writes its own description, so the PR template can't apply to its PRs, yet the owner still needs the evidence; PRs 25 and 26 were merged with the evidence in a PR comment instead. The owner's \"Option C it is.\" picked the Dependabot merge policy, and this comment was accepted only in a blanket answer (2026-11-09). His own words, that release PRs are his, are DOD-006's. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Before a bot-described PR is merged, the agent handling it posts the evidence the template asks for as a PR comment"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "It keeps its description, and the comment lists 'What and why', 'Red → green evidence', 'Checks run', 'For the owner' and 'Not verified'"
        by: agent
        proposed: "2026-11-08, commit 9dc2caef (the template's headings by name from commit 124ae525, 2026-11-09)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "The comment names the head commit its counts come from, the commit the PR is merged at, and a new one is posted when the head moves"
        by: agent
        proposed: "2026-11-08, commit 9e9a6a97"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "The comment stands in for the complete description a merge needs, whoever merges the PR"
        by: agent
        proposed: "2026-11-08, commit 00fc2008"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0035", "ADR-0041", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "finish-work step 5 posts the comment and checks it names the head commit before a merge"
    scope: core
    paths: ["**"]
  - id: CRF-022
    statement: "A safety net that stays (a retry, a guard for a case that shouldn't happen, a suppressed warning) is labelled as one where it lives, with the reason it's needed."
    why: "Split from CRF-001 on 2026-11-29 (ADR-0090 decision 17): the owner's words forbid any workaround, and this clause, an agent's, allows a labelled net; it had only the blanket yes of the 2026-11-13 rules audit. Kit.CodeShape's '// CRF-001 safety net:' label on each '!' is STY-005's requirement, and names this clause. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "A safety net that stays is labelled as one where it lives, with the reason it's needed"
        by: agent
        proposed: "2026-11-08, kit session 90a76337 (the agent's reply about the Stryker report check)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review (docs/code-review.md) reports an unlabelled safety net; STY-024 checks the label on each null-forgiving operator"
    scope: core
    paths: ["**"]
  - id: CRF-023
    statement: "A design known to be worse is never shipped as good enough without saying so: the PR names the better design and why it waits, and plans it (a scorecard gap, or a follow-up PR or session)."
    why: "Split from CRF-002 on 2026-11-29 (ADR-0090 decision 17): the owner's words say never settle, and this exception, an agent's, lets a design wait if it's disclosed and planned; it had only the blanket yes of the 2026-11-13 rules audit. The PR template's 'For the owner' and 'Not verified' sections carry it. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Without saying so: name the better design and why it waits, and plan it in the same PR (a scorecard gap, or a follow-up PR or session)"
        by: agent
        proposed: "2026-11-10, PR 36 (the craft standard, commit b9cdf170, and its review 1, commit c36cd003)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review, and the PR template's For the owner and Not verified sections"
    scope: core
    paths: ["**"]
  - id: COM-005
    statement: "Point to a button, setting or screen only after confirming it exists (current docs or a screenshot); otherwise say you're not sure, do the step yourself, or say how to check."
    why: "The owner couldn't find UI that agents described, four times across two projects (\"I don't see that anywhere in this interface man...\", 2026-10-26); his words name the problem, and the remedy is an agent's. It had no authority parts. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Point to a button, setting or screen only after confirming it exists (current docs or a screenshot)"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "Otherwise say you're not sure, do the step yourself, or say how to check"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool"
    scope: core
    paths: ["**"]
  - id: COM-009
    statement: "Never merge past an unanswered question the pull request depends on."
    why: "COM-007's merge hold, which an agent added after a pull request merged before the owner could answer its questions (2026-11-09); his words named the problem, not this remedy. COM-007 keeps asking in the chat; finish-work steps 4 and 5 apply the hold. The owner adopted it as an agent rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: agent
    status: accepted
    strength: must
    origin:
      - part: "Never merge past an unanswered question the pull request depends on"
        by: agent
        proposed: "2026-11-09, PR 34"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "finish-work steps 4 and 5 hold a merge while a question the PR depends on is unanswered"
    scope: core
    paths: ["**"]
---

# Agent rules

How an AI agent behaves in a repo built with the kit: asking before what can't be undone, reporting honestly, leaving decisions to the developer (ADR-0103). Each rule is the owner's, adopted in his own words, and ranks with the kit's defaults: below a developer's own preferences, above the authorities (ADR-0090 decision 16). None needs an onboarding question. A developer can decline one in their preferences file (ADR-0091, decision 18), except the asks in AGENTS.md's "Always ask" and the hard limits' parts: the release-PR and hard-limit-yes parts of SEC-003 and GIT-003.

The rules about an app's code and the team's way of working are kit defaults, in each topic's file; the quoted ones are the authorities'.
