#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

# The same rule is stated in several places, and reviewers kept finding one copy left behind (PRs 33, 35 and
# 37: a list missing "branch protection", Dependabot alerts, or a guardrail). These tests check that each copy
# names every item, so CI catches the drift instead of a review round (owner, 2026-11-10).

Describe 'Rules stated in several places agree' {
    BeforeAll {
        $root = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path

        function Read-Text([string] $RelativePath) { [IO.File]::ReadAllText((Join-Path $root $RelativePath)) }

        # Only the list itself: the text after $Start, up to the first later match of $End. Neither the words that
        # open the list nor anything around it can name an item for it.
        function Get-Between([string] $Text, [string] $Start, [string] $End) {
            $match = [regex]::Match($Text, "(?s)$Start(.*?)(?=$End)")
            $match.Success | Should -BeTrue -Because "'$Start' should open a list that '$End' ends"
            $match.Groups[1].Value
        }

        $agents = Read-Text 'AGENTS.md'
        # The owner's policy of 2026-11-29: SEC-003 holds the asks in his words, and SEC-026 the rest (agent rules, both
        # in agent-rules.md since ADR-0103), so the
        # two together are the copy "Always ask" agrees with.
        $sec026 = Get-Between (Read-Text 'docs/standards/agent-rules.md') 'id: SEC-026\s+statement:' '\r?\n'
        $askCopies = [ordered]@{
            'AGENTS.md "Always ask"' = Get-Between $agents 'In both modes, ask the owner first before you:' '\r?\n\r?\n'
            'SEC-003'                = (Get-Between (Read-Text 'docs/standards/agent-rules.md') 'id: SEC-003\s+statement:' '; and agents never') + ' ' + (Get-Between $sec026 '' '; and in review mode')
            'README "both modes"'    = Get-Between (Read-Text 'README.md') 'In both modes, the agent asks before:' '\r?\n\r?\n'
        }
        # The guardrails, as two lists in each copy: the hard limits, which wait for the owner's yes, then the others,
        # which merge with their undo on the PR (ADR-0100).
        $finishWork = Read-Text '.claude/skills/finish-work/SKILL.md'
        $guardrailCopies = [ordered]@{
            'AGENTS.md "Working modes"' = Get-Between $agents 'The hard limits are what keeps these safe' '- \*\*Review\.\*\*'
            'finish-work step 5'        = Get-Between $finishWork 'The hard limits are what keeps these safe' 'Such a PR merges in auto mode'
        }
        $hardLimitCopies = [ordered]@{
            'AGENTS.md "Working modes"' = Get-Between $agents 'The hard limits are what keeps these safe' 'The other guardrails merge with the comment'
            'finish-work step 5'        = Get-Between $finishWork 'The hard limits are what keeps these safe' 'A PR that changes any of them needs the owner'
        }
    }

    # Owner, 2026-11-28: his yes only for the hard limits (he called them "the floor"), which include what enforces them
    # and the rule that a change to them waits for him (review round 1 of ADR-0100's PR).
    It 'every copy of the hard limits names <Item>' -ForEach @(
        @{ Item = 'secrets' }, @{ Item = 'SEC-001' }, @{ Item = 'secret scan' }
        @{ Item = 'main''s protection' }, @{ Item = '"main protection" ruleset' }, @{ Item = 'branch protection' }
        @{ Item = 'merge settings' }, @{ Item = 'checks the ruleset requires' }, @{ Item = 'force-push' }
        @{ Item = 'releases' }, @{ Item = '"release tags" ruleset' }, @{ Item = 'release PRs are the owner''s' }
        @{ Item = 'money and cloud' }, @{ Item = 'deletions' }, @{ Item = 'rewriting history' }, @{ Item = 'git reset --hard' }
        @{ Item = 'git clean' }, @{ Item = 'installs' }, @{ Item = 'visibility' }, @{ Item = 'making a repo public' }
        @{ Item = '\.gitleaksignore' }, @{ Item = 'this rule' }, @{ Item = '"Always ask"' }, @{ Item = 'GIT-003' }, @{ Item = 'SEC-003' }
    ) {
        foreach ($copy in $hardLimitCopies.GetEnumerator()) {
            $copy.Value | Should -Match $Item -Because "$($copy.Key) should name '$Item' in the hard limits"
        }
    }

    # Items are regular expressions, so one item can match each copy's own wording.
    It 'every copy of the "always ask" list names <Item>' -ForEach @(
        @{ Item = 'money' }, @{ Item = 'cloud' }, @{ Item = 'delet' }, @{ Item = 'rewrit' }, @{ Item = 'app repo' }
        @{ Item = 'public' }, @{ Item = 'connector' }, @{ Item = 'install' }, @{ Item = 'ruleset' }
        @{ Item = 'branch protection' }, @{ Item = 'merge settings' }, @{ Item = 'Dependabot alerts' }
        @{ Item = 'security updates' }, @{ Item = 'CI check' }, @{ Item = 'switch\w* the (working )?mode' }
        @{ Item = 'undone' }, @{ Item = 'secret scan' }
    ) {
        foreach ($copy in $askCopies.GetEnumerator()) {
            $copy.Value | Should -Match $Item -Because "$($copy.Key) should name '$Item'"
        }
    }

    It 'AGENTS.md and SEC-003 both ask before <Item>' -ForEach @(
        @{ Item = 'hard limits' }, @{ Item = 'unmerged work|work that isn''t merged' }
    ) {
        # README says hard limits in "Working modes", and "deleting or rewriting anything" covers unmerged work.
        foreach ($name in 'AGENTS.md "Always ask"', 'SEC-003') {
            $askCopies[$name] | Should -Match $Item -Because "$name should name '$Item'"
        }
    }

    # Releases are the owner's: agents never merge a release PR or publish a release, in either mode (owner,
    # 2026-11-07). The ask lists used to say "ask first", which contradicted GIT-003 (rules audit, C1).
    It 'no copy of the "always ask" list offers to ask before a release' {
        foreach ($copy in $askCopies.GetEnumerator()) {
            # SEC-003 names how releases are guarded among the hard limits a change to which waits for the owner's yes.
            $copy.Value -replace '\(these asks, and how secrets and releases are guarded\)', '' | Should -Not -Match 'release' -Because "$($copy.Key) shouldn't offer to ask: agents never do it"
        }
    }

    It '<Name> says agents never merge a release PR' -ForEach @(
        @{ Name = 'AGENTS.md "Always ask"'; Path = 'AGENTS.md'; Start = '## Always ask'; End = '\r?\n## ' }
        @{ Name = 'SEC-003'; Path = 'docs/standards/agent-rules.md'; Start = 'id: SEC-003\s+statement:'; End = '\r?\n' }
        @{ Name = 'GIT-003'; Path = 'docs/standards/agent-rules.md'; Start = 'id: GIT-003\s+statement:'; End = '\r?\n' }
    ) {
        Get-Between (Read-Text $Path) $Start $End | Should -Match 'never (merge\w* )?a release PR' -Because "$Name should say never"
    }

    # GIT-003 is about merging only; the two lists that used to ask before a release also ban publishing one
    # (Copilot's review of PR 66: without this, dropping "or publish a release" passed).
    It '<Name> says agents never publish a release either' -ForEach @(
        @{ Name = 'AGENTS.md "Always ask"'; Path = 'AGENTS.md'; Start = '## Always ask'; End = '\r?\n## ' }
        @{ Name = 'SEC-003'; Path = 'docs/standards/agent-rules.md'; Start = 'id: SEC-003\s+statement:'; End = '\r?\n' }
    ) {
        Get-Between (Read-Text $Path) $Start $End | Should -Match 'never merge\w* a release PR or publish\w* a release' -Because "$Name should ban publishing too"
    }

    # SEC-003 is one sentence, so this list is checked against it rather than generated (ADR-0065).
    It 'AGENTS.md "Also ask in review mode" and SEC-026''s review part both name <Item>' -ForEach @(
        @{ Item = 'dependenc' }, @{ Item = '\bCI\b' }, @{ Item = 'repo settings' }, @{ Item = 'outside (this|the) repo' }
    ) {
        $agentsReview = Get-Between $agents 'In review mode, also ask the owner first before you:' '\r?\n\r?\n'
        $secReview = Get-Between $sec026 'in review mode, also before' '\."'
        $agentsReview | Should -Match $Item -Because "AGENTS.md's review-mode list should name '$Item'"
        $secReview | Should -Match $Item -Because "SEC-003's review part should name '$Item'"
    }

    It 'every copy of the guardrail list names <Item>' -ForEach @(
        @{ Item = '"Working modes"' }, @{ Item = '"Always ask"' }, @{ Item = 'SEC-003' }, @{ Item = '\.claude/settings\.json' }
        @{ Item = 'Set-AgentMode\.ps1' }, @{ Item = '`reviewer` agent' }, @{ Item = 'code-review\.instructions\.md' }, @{ Item = 'ruleset' }, @{ Item = 'branch protection' }
        @{ Item = 'merge settings' }, @{ Item = 'CI check' }, @{ Item = 'cooldown' }, @{ Item = 'New-KitApp' }
        @{ Item = 'Dependabot alerts and security updates' }, @{ Item = 'other than a secret scan' }
    ) {
        foreach ($copy in $guardrailCopies.GetEnumerator()) {
            $copy.Value | Should -Match $Item -Because "$($copy.Key) should name '$Item'"
        }
    }

    It 'AGENTS.md''s guardrail list names the finish-work skill' {
        # finish-work calls itself "this skill".
        $guardrailCopies['AGENTS.md "Working modes"'] | Should -Match '`finish-work` skill'
    }

    # Which Dependabot PRs an agent may merge in auto mode (ADR-0041, widened to pip and Docker by ADR-0106, owner,
    # 2026-12-12): each copy has two lists, what an agent merges and what stays the owner's, read apart so a kind moved
    # from one to the other fails too (review 1 of ADR-0106's PR).
    Context 'the Dependabot merge scope' {
        BeforeAll {
            $readme = Read-Text 'README.md'
            $dependabot = Read-Text '.github/dependabot.yml'
            $agentLists = [ordered]@{
                'AGENTS.md "Working modes"' = Get-Between $agents 'You may merge a Dependabot PR' ';'
                'finish-work step 5'        = Get-Between $finishWork 'If it''s Dependabot''s, it''s only' '\(ADR-0041'
                'README "Merging"'          = Get-Between $readme 'and Dependabot''s patch and minor updates of' '\(ADR-0041'
                'README "CI"'               = Get-Between $readme 'In auto mode an agent merges its patch and minor updates of' ';'
                'dependabot.yml header'     = Get-Between $dependabot 'Agents merge' 'in auto mode'
            }
            $ownerLists = [ordered]@{
                'AGENTS.md "Working modes"' = Get-Between $agents 'You may merge a Dependabot PR[^;]*;' 'are the owner''s to merge'
                # Step 5 names the owner's ecosystems after its heading, and majors, 0.x and Actions where it classes a version.
                'finish-work step 5'        = (Get-Between $finishWork '\(ADR-0041, ADR-0106\)\.' 'All of these must hold') + ' ' + (Get-Between $finishWork '\*\*The version change is a patch or minor\.\*\*' 'For the SDK')
                'README "Merging"'          = Get-Between $readme 'undo on the PR;' 'are yours'
                'README "CI"'               = Get-Between $readme 'In auto mode an agent merges its patch and minor updates of[^;]*;' 'are the owner''s'
                'dependabot.yml header'     = Get-Between $dependabot 'in auto mode \(ADR-0041, ADR-0106\);' 'are the owner''s'
            }
        }

        It 'every copy names <Item> among what an agent merges' -ForEach @(
            @{ Item = 'NuGet' }, @{ Item = '\.NET tool' }, @{ Item = 'SDK' }, @{ Item = 'pip' }, @{ Item = 'Docker' }
        ) {
            foreach ($copy in $agentLists.GetEnumerator()) {
                $copy.Value | Should -Match $Item -Because "$($copy.Key) should let an agent merge '$Item' updates"
            }
        }

        It 'every copy names <Item> among what stays the owner''s, and not among what an agent merges' -ForEach @(
            @{ Item = 'major' }, @{ Item = '0\.x' }, @{ Item = 'Actions' }, @{ Item = 'PMD' }, @{ Item = 'gitleaks' }
            @{ Item = 'Playwright' }
        ) {
            foreach ($copy in $ownerLists.GetEnumerator()) {
                $copy.Value | Should -Match $Item -Because "$($copy.Key) should keep '$Item' the owner's"
            }
            foreach ($copy in $agentLists.GetEnumerator()) {
                $copy.Value | Should -Not -Match $Item -Because "$($copy.Key) shouldn't let an agent merge '$Item'"
            }
        }

        # Dependabot applies no cooldown to MCR images (GAP-046), so this wait is the only one an image gets, and it
        # counts from Dependabot's commit, not the build date or the PR's opening (reviews 1 and 2 of ADR-0106's PR).
        It 'finish-work step 5 waits 7 days from Dependabot''s last commit before an image merges' {
            $wait = Get-Between $finishWork '\*\*A Docker image''s PR has waited' '\r?\n'
            $wait | Should -Match '7 days since its last Dependabot commit'
            $wait | Should -Match '`committedDate` of the PR''s last commit'
            $wait | Should -Match 'A rebase restarts the count'
            Get-Between (Read-Text '.github/dependabot.yml') 'The SQL Server image the sample' 'package-ecosystem' |
                Should -Match 'last commit to its PR is 7 days old' -Because 'the SQL Server entry points at the same wait'
        }

        # Calendar versions (certifi 2026.11.20, gevent 26.9.0 in Locust's pins) promise no compatibility, so SemVer's
        # patch and minor can't be read from them (review 2 of ADR-0106's PR).
        It 'finish-work step 5 keeps a calendar-versioned update the owner''s' {
            Get-Between $finishWork '\*\*The version change is a patch or minor\.\*\*' '\r?\n' |
                Should -Match 'calendar version[^.]*is the owner''s'
        }

        # Python's minors can remove modules (PEP 594), so a tag's version reads as SemVer only where its project says
        # it follows SemVer (review 3 of ADR-0106's PR).
        It 'finish-work step 5 reads a Docker tag''s version as SemVer only for a project that follows it' {
            Get-Between $finishWork '\*\*The version change is a patch or minor\.\*\*' '\r?\n' |
                Should -Match 'A tag change is classed by the version in the tag, as SemVer counts it, only when the image''s project follows SemVer[^;]*; otherwise it''s the owner''s, as Python''s `3\.12` . `3\.13` is, since a Python minor can remove modules'
        }
    }

    It 'the plan checklist''s Accessibility heading points at UI-001 in its standard' {
        # The checklist points at the rule instead of restating WCAG's criteria, so the two can't disagree (CRF-003).
        $checklist = Get-Between (Read-Text '.claude/skills/plan-checklist/SKILL.md') '## Accessibility' '\r?\n## '
        $checklist | Should -Match 'UI-001' -Because 'the Accessibility heading should name the rule'
        $checklist | Should -Match '`docs/standards/ui\.md`' -Because 'the Accessibility heading should name where the rule lives'
        # \r? because a Windows checkout has CRLF line endings (.gitattributes: text=auto).
        Read-Text 'docs/standards/ui.md' | Should -Match '(?m)^\s+- id: UI-001\r?$'
    }

    # The README summarizes "Whose rules win" for new readers (2026-11-15); AGENTS.md is the source, so the summary
    # must name each layer and each tie-breaker AGENTS.md does. ADR-0090 decision 16 (the owner, 2026-11-29): a
    # developer's preferences, then the kit's defaults, then the quoted authorities, and no floor layer.
    It 'the README''s "Whose rules win" names <Item>, as AGENTS.md does' -ForEach @(
        @{ Item = 'developer''s own preferences' }, @{ Item = 'stricter' }, @{ Item = 'looser' }, @{ Item = 'kit defaults' }
        @{ Item = 'origin' }, @{ Item = 'outside authorities' }, @{ Item = 'quoted' }, @{ Item = 'more specific' }
        @{ Item = 'conflict' }, @{ Item = 'hard limits' }, @{ Item = 'proposals' }
    ) {
        $copies = [ordered]@{
            'AGENTS.md "Whose rules win"' = Get-Between $agents '## Whose rules win' '\r?\n## '
            # Without the diagram's accessible title and description, so what a reader sees names each item.
            'README "Whose rules win"'    = (Get-Between (Read-Text 'README.md') '## Whose rules win' '\r?\n## ') -replace '(?m)^\s*acc(Title|Descr):.*$', ''
        }
        foreach ($copy in $copies.GetEnumerator()) {
            $copy.Value | Should -Match "(?i)$Item" -Because "$($copy.Key) should name '$Item'"
        }
    }

    It 'no copy of "Whose rules win" has a floor layer' {
        $copies = [ordered]@{
            'AGENTS.md "Whose rules win"' = Get-Between $agents '## Whose rules win' '\r?\n## '
            'README "Whose rules win"'    = Get-Between (Read-Text 'README.md') '## Whose rules win' '\r?\n## '
        }
        foreach ($copy in $copies.GetEnumerator()) {
            $copy.Value | Should -Not -Match '(?i)\bfloor\b' -Because "$($copy.Key) should have no floor layer (ADR-0090 decision 16)"
        }
    }
}
