#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }, @{ ModuleName = 'powershell-yaml'; ModuleVersion = '0.4.12' }

# Guards the repo's agent configuration: a broken skill or a dropped review-mode ask is a real gap.

Describe 'Agent configuration' {
    BeforeAll {
        $repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        Import-Module -Name (Join-Path $repoRoot 'tools' 'KitFrontMatter.psm1') -Force

        function Get-Json([string] $RelativePath) {
            $path = Join-Path $repoRoot $RelativePath
            if (-not (Test-Path $path)) { return $null }
            Get-Content -Path $path -Raw | ConvertFrom-Json -AsHashtable
        }

        $settings = Get-Json '.claude/settings.json'
        $permissions = if ($settings -and $settings.ContainsKey('permissions')) { $settings['permissions'] } else { @{} }
        function Get-RuleList([string] $Kind) {
            if ($permissions.ContainsKey($Kind)) { @($permissions[$Kind]) } else { @() }
        }
    }

    # The shared .claude/settings.json has no permission rules since ADR-0102; review mode's asks live in the owner's
    # own .claude/settings.local.json, which Set-AgentMode.ps1 writes (ADR-0035).
    Context 'review mode''s ask rules' {
        # Auto mode is the default (ADR-0035): the rules review mode adds can't also be in the shared file, or
        # auto mode would ask too. Review mode adds them to the owner's .claude/settings.local.json.
        It 'leaves the review-mode rules out of the shared settings: <Rule>' -ForEach @(
            @{ Rule = 'Bash(gh pr merge *)' }, @{ Rule = 'PowerShell(gh pr merge *)' }
            @{ Rule = 'Bash(gh repo edit *)' }, @{ Rule = 'PowerShell(gh repo edit *)' }
            @{ Rule = 'Bash(dotnet add * package *)' }, @{ Rule = 'PowerShell(dotnet add * package *)' }
            @{ Rule = 'Edit(./**/Directory.Packages.props)' }, @{ Rule = 'Edit(./**/Directory.Build.props)' }
            @{ Rule = 'Edit(./nuget.config)' }, @{ Rule = 'Edit(./global.json)' }, @{ Rule = 'Edit(./.config/dotnet-tools.json)' }
            @{ Rule = 'Edit(./.github/workflows/**)' }, @{ Rule = 'Edit(./.github/dependabot.yml)' }
        ) {
            (Get-RuleList 'ask') -ccontains $Rule | Should -BeFalse
            . (Join-Path $repoRoot 'tools' 'Set-AgentMode.ps1')
            $script:ReviewAskRules | Should -Contain $Rule -Because 'review mode must still ask for it'
        }

        It 'gives review mode exactly its ask rules' {
            . (Join-Path $repoRoot 'tools' 'Set-AgentMode.ps1')
            @($script:ReviewAskRules | Sort-Object) | Should -Be @(
                'Bash(dotnet add * package *)', 'Bash(gh pr merge *)', 'Bash(gh repo edit *)'
                'Edit(./.config/dotnet-tools.json)', 'Edit(./.github/dependabot.yml)', 'Edit(./.github/workflows/**)'
                'Edit(./**/Directory.Build.props)', 'Edit(./**/Directory.Packages.props)', 'Edit(./global.json)', 'Edit(./nuget.config)'
                'PowerShell(dotnet add * package *)', 'PowerShell(gh pr merge *)', 'PowerShell(gh repo edit *)'
            )
        }
    }

    Context 'MCP servers' {
        It 'configures the Microsoft Learn server in <File> under "<Key>"' -ForEach @(
            @{ File = '.mcp.json'; Key = 'mcpServers' }          # Claude Code and Visual Studio
            @{ File = '.vscode/mcp.json'; Key = 'servers' }      # VS Code
        ) {
            $json = Get-Json $File
            $server = if ($json -and $json.ContainsKey($Key) -and $json[$Key].ContainsKey('microsoft-learn')) { $json[$Key]['microsoft-learn'] } else { @{} }

            $server['type'] | Should -Be 'http'
            $server['url'] | Should -Be 'https://learn.microsoft.com/api/mcp'
        }
    }

    # ADR-0067: the reviewer agent reviews every branch, against the code-review instructions and the rule files.
    # The owner's yes for a guardrail PR is given in chat, which neither GitHub nor Copilot can see; a PR comment
    # records it, so each guardrail merge can be checked from the PR alone (owner, 2026-11-13; Copilot's review of PR 66).
    # Cleanup step 4 of the rules audit: these sections hold the rules themselves, filled by Build-AgentRules, not a
    # hand-made copy that drifts (CRF-003, ADR-0065); Build-AgentRules -Check keeps the blocks current.
    Context 'rule sections generated from the standards' {
        It '<File>''s "<Section>" section holds the rules of <Standard>' -ForEach @(
            @{ File = 'AGENTS.md'; Section = 'Git'; Standard = 'git.md' }
            @{ File = 'AGENTS.md'; Section = 'Done means'; Standard = 'definition-of-done.md' }
            @{ File = 'templates/app/AGENTS.md'; Section = 'Done means'; Standard = 'definition-of-done.md' }
        ) {
            $text = Get-Content -Raw -LiteralPath (Join-Path $repoRoot $File)
            $body = [regex]::Match($text, "(?s)## $([regex]::Escape($Section))\r?\n(.*?)(?=\r?\n## |\r?\n<!-- kit:end|\z)").Groups[1].Value

            $body | Should -Match ([regex]::Escape("<!-- rules from docs/standards/$Standard"))
            $body | Should -Match '<!-- end rules -->'
        }
    }

    # The kit's one watcher (owner, 2026-11-14): every place that tells an agent how to wait for a review or CI names it.
    Context 'watching a pull request' {
        It '<File> names Wait-PullRequest' -ForEach @(
            @{ File = '.claude/skills/finish-work/SKILL.md' }
            @{ File = '.claude/skills/address-review/SKILL.md' }
            @{ File = 'AGENTS.md' }
            @{ File = 'templates/app/AGENTS.md' }
        ) {
            Get-Content -Raw -LiteralPath (Join-Path $repoRoot $File) | Should -Match '\bWait-PullRequest\b'
        }

        # A foreground wait costs no model call while it runs; a background one's notice arrived 6.5 hours late on kit PR
        # #73 (ADR-0068). Every line naming Wait-PullRequest is checked, so "background" anywhere on one fails. None states
        # the time-out: its one source is the module's default (CRF-003; the first review round of ADR-0068's PR).
        It '<File> runs Wait-PullRequest in the foreground, never in the background, and leaves its time-out to the module' -ForEach @(
            @{ File = '.claude/skills/finish-work/SKILL.md' }
            @{ File = '.claude/skills/address-review/SKILL.md' }
            @{ File = 'CLAUDE.md' }
            @{ File = 'AGENTS.md' }
            @{ File = 'templates/app/AGENTS.md' }
        ) {
            $lines = @(Get-Content -LiteralPath (Join-Path $repoRoot $File) | Where-Object { $_ -match '\bWait-PullRequest\b' })

            @($lines | Where-Object { $_ -match '(?i)\bforeground\b' }) | Should -Not -BeNullOrEmpty
            @($lines | Where-Object { $_ -match '(?i)\bbackground\b' }) | Should -BeNullOrEmpty
            @($lines | Where-Object { $_ -match '(?i)\b\d+\s*min(ute)?s?\b|-TimeoutMinutes\s+\d' }) | Should -BeNullOrEmpty
        }

        # Both of finish-work's instructions to wait say foreground, not just one of them (the fix round of ADR-0068's PR).
        It 'finish-work says foreground in each instruction to wait' {
            $lines = @(Get-Content -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md'))
            $instructions = @($lines | Where-Object { $_ -match '^- \*\*Watch for CI|^  - \*\*CI or a Copilot review\*\*' })

            $instructions.Count | Should -Be 2
            @($instructions | Where-Object { $_ -notmatch '(?i)\bin the foreground\b' }) | Should -BeNullOrEmpty
        }

        It 'finish-work never polls in a loop, never waits in a background shell job, and ends the turn while the owner decides' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')

            $skill | Should -Match '\*\*Never poll in a loop\.\*\*'
            $skill | Should -Match '\*\*Not in a background shell job either\.\*\*'
            $skill | Should -Match '(?i)\*\*Waiting on the owner\*\*[^\n]*\bthen end the turn\b'
        }

        # Wait-PullRequest covers most of what the desktop app's PR monitor did, which woke the session about 20 times on kit
        # PR #73 (ADR-0068).
        It '<File> leaves the desktop app''s PR monitor off by default' -ForEach @(
            @{ File = '.claude/skills/finish-work/SKILL.md' }
            @{ File = '.claude/skills/address-review/SKILL.md' }
        ) {
            Get-Content -Raw -LiteralPath (Join-Path $repoRoot $File) | Should -Match '(?i)PR monitor[^.\n]*\boff by default\b'
        }

        It 'finish-work turns the PR monitor on only when the owner asks' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')

            $skill | Should -Match '(?i)Turn it on for a PR only when the owner asks'
        }

        # With the monitor off, a plain PR comment posted between turns reaches no check, and the kit is public, so anyone can
        # post one: step 5 reads them before a merge (review round 3 of ADR-0068's PR).
        It 'finish-work reads people''s plain PR comments before a merge' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')
            $merge = [regex]::Match($skill, '(?s)## 5\. Merge, in auto mode(.*?)(?=\r?\n## )').Groups[1].Value

            $merge | Should -Match '(?i)\*\*No plain PR comment from a person is unanswered\.\*\*[^\n]*gh pr view <n> --comments'
        }
    }

    # Review that costs less without reviewing less (ADR-0068): the first round sees everything; a fix round sees the fix.
    Context 'review rounds' {
        It 'finish-work runs the first round on the session''s own model, over the whole branch' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')

            $skill | Should -Match '(?i)\*\*The first round reviews the whole branch, on the session''s own model\*\* \(in Claude Code, leave the agent''s `model` unset\)'
        }

        It 'finish-work reviews a fix round''s diff only, on a cheaper model only when it is small and touches no guardrail' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')

            $skill | Should -Match 'run one `reviewer` on the new commits only'
            $skill | Should -Match 'git diff <reviewed head>\.\.HEAD'
            $skill | Should -Match '(?i)under 100 changed lines[^.\n]*\band touches no guardrail \(step 5 lists them\), run it on a cheaper model\b'
            $skill | Should -Match '(?i)run it on a cheaper model[^\n]*\. Otherwise use the session''s model\.'
        }

        It 'the reviewer agent reviews a fix round''s diff, not the whole branch' {
            $agent = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'agents' 'reviewer.md')

            $agent | Should -Match '\*\*A fix round\*\*[^\n]*git diff <reviewed head>\.\.HEAD'
            $agent | Should -Match '\*\*A fix round\*\*[^\n]*Read the rest of the branch only where the fix reaches it'
        }

        # Owner, 2026-11-28 ("Cap at 3, then ask me"): reviews end at a clean round or after the third, when the owner
        # decides each blocking or should-fix finding still open. It reverses his 2026-11-09 "no cap".
        It 'finish-work ends the reviews after the third round, with the owner deciding what''s still open' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')
            $review = [regex]::Match($skill, '(?s)## 2\.(.*?)(?=\r?\n## )').Groups[1].Value

            $review | Should -Match '\*\*At most three rounds\*\* \(owner, 2026-11-28\)'
            $review | Should -Match '(?i)ask the owner in the chat to decide each'
        }

        # Review round 1 of ADR-0100's PR: after the third round, only the fixes the owner asked for may follow it.
        It 'finish-work step 5 merges after a third round only with the owner''s fixes on top of it' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')
            $merge = [regex]::Match($skill, '(?s)## 5\. Merge, in auto mode(.*?)(?=\r?\n## )').Groups[1].Value

            $merge | Should -Match 'that round''s head plus only the commits that make the fixes he asked for here'
            $merge | Should -Match 'anything else needs his decision'
        }

        It 'DOD-003 ends the reviews at a clean round or after the third' {
            $frontMatter = Read-FrontMatter -Path (Join-Path $repoRoot 'docs' 'standards' 'definition-of-done.md')
            $statement = "$((@($frontMatter['rules'] | Where-Object { $_['id'] -eq 'DOD-003' })[0])['statement'])"

            $statement | Should -Match 'or after the third round'
        }

        # Owner, 2026-11-28 ("Don't wait for it"): mutation testing holds no merge, and its red run becomes a fix. Every
        # other check and run still holds it, required or not, as ADR-0062 and ADR-0095 say (review round 1 of ADR-0100's PR).
        It 'finish-work merges without waiting for mutation testing, and still waits for every other run' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')
            $open = [regex]::Match($skill, '(?s)## 4\. Open the PR(.*?)(?=\r?\n## )').Groups[1].Value
            $merge = [regex]::Match($skill, '(?s)## 5\. Merge, in auto mode(.*?)(?=\r?\n## )').Groups[1].Value

            $open | Should -Match 'CI here is every check and workflow run on the head, required or not'
            $open | Should -Match '(?i)don''t wait for mutation testing'
            $open | Should -Match '(?i)a red mutation run[^.\n]*\bfix\b'
            $merge | Should -Match '`UNSTABLE` when the only failing or pending runs are mutation testing'
            $merge | Should -Match '`gh pr checks <n>` passes apart from mutation testing'
            $merge | Should -Not -Match '--required'
        }

        It 'AGENTS.md "Working modes" merges once CI has passed, mutation testing aside' {
            $agents = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'AGENTS.md')
            $modes = [regex]::Match($agents, '(?s)## Working modes(.*?)(?=\r?\n## )').Groups[1].Value

            $modes | Should -Match 'once CI has passed at its head commit \(every check and run, required or not, except mutation testing'
        }

        # Each call carries the whole conversation, so a PR's work starts in a session of its own (Claude Code, ADR-0068).
        It 'CLAUDE.md starts each new PR''s work in a fresh session' {
            Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'CLAUDE.md') | Should -Match '(?i)Start each new PR''s work in a fresh session'
        }

        It 'is exported by KitReview.psm1, which apps get' {
            Import-Module -Name (Join-Path $repoRoot 'tools' 'KitReview.psm1') -Force
            Get-Command Wait-PullRequest -Module KitReview -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }
    }

    Context 'guardrail merges' {
        It 'finish-work records the owner''s yes on the PR, with his words and the head commit, before merging' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')
            $step = [regex]::Match($skill, '(?s)A PR that changes any of them(.*?)(?=\r?\n- \*\*|\r?\n## )').Groups[1].Value

            $step | Should -Match 'PR comment'
            $step | Should -Match 'his words'
            $step | Should -Match 'head commit'
            $step | Should -Match 'before (you )?merg'
        }

        It 'AGENTS.md "Working modes" says the yes is recorded on the PR' {
            $agents = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'AGENTS.md')
            $modes = [regex]::Match($agents, '(?s)## Working modes(.*?)(?=\r?\n## )').Groups[1].Value

            $modes | Should -Match 'record (it|his yes) on the PR'
        }

        # Owner, 2026-11-28: his yes only for a change to the hard limits (he called them "the floor"); every other
        # guardrail change merges in auto mode with its undo on the PR. His yes holds while the PR's own change to the hard
        # limits stays as he saw it. The kit says "hard limits", not "the floor", which once named a layer of "Whose rules
        # win" (review round 1 of ADR-0100's PR; that layer was dropped on 2026-11-29, ADR-0090 decision 16).
        It 'AGENTS.md "Working modes" asks the owner''s yes only for a change to the hard limits, and names them' {
            $agents = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'AGENTS.md')
            $modes = [regex]::Match($agents, '(?s)## Working modes(.*?)(?=\r?\n## )').Groups[1].Value

            $modes | Should -Match 'changes \*\*the hard limits\*\* needs the owner''s yes'
            foreach ($item in 'secrets', 'main''s protection', 'releases', 'money and cloud', 'deletions', 'installs', 'visibility', 'this rule') {
                $modes | Should -Match "(?m)^  - \*\*$item\*\*:" -Because "the hard limits name $item"
            }
            $modes | Should -Match 'Guardrail change, merged in auto mode'
            $modes | Should -Match 'git revert -m 1 <merge commit>'
            $modes | Should -Not -Match 'A commit pushed after his yes needs a new yes'
            $modes | Should -Match 'His yes holds while the PR''s own change to the hard limits stays as he saw it'
            $modes | Should -Not -Match '\bthe floor\b'
        }

        It 'AGENTS.md "Always ask" asks before merging a change to the hard limits' {
            $agents = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'AGENTS.md')
            $ask = [regex]::Match($agents, '(?s)## Always ask(.*?)(?=\r?\n## )').Groups[1].Value

            $ask | Should -Match '(?m)^- switch the working mode, or merge a change to the hard limits \(see "Working modes"'
            $ask | Should -Match 'remove or weaken a required CI check or a secret scan'
        }

        It 'finish-work step 5 holds a change to the hard limits for the owner''s yes, compared mechanically, and logs every other guardrail change with its undo' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')
            $merge = [regex]::Match($skill, '(?s)## 5\. Merge, in auto mode(.*?)(?=\r?\n## )').Groups[1].Value

            $merge | Should -Match '\*\*If it changes the hard limits, the owner has said yes for it\.\*\*'
            $merge | Should -Match ([regex]::Escape('git diff origin/main...HEAD -- <files>'))
            $merge | Should -Match 'a conflict resolved in a hard limit''s text needs a new yes'
            $merge | Should -Match 'Before you merge, run it again and compare: where a hard limit''s part differs, ask again\.'
            $files = [regex]::Match($merge, 'for the files that hold them \((.*?)\)\. Before you merge').Groups[1].Value
            foreach ($file in '`AGENTS.md`', '`.gitleaksignore`', '`docs/standards/security.md`', '`docs/standards/agent-rules.md`', '`docs/proposals/security.md`', '`docs/proposals/git.md`', 'secret scans') {
                $files | Should -Match ([regex]::Escape($file)) -Because "his yes is compared over $file"
            }
            $merge | Should -Match 'Guardrail change, merged in auto mode'
            $merge | Should -Match 'git revert -m 1 <merge commit>'
            $merge | Should -Not -Match 'A commit pushed after his yes needs a new yes'
            $merge | Should -Not -Match '\bthe floor\b'
        }

        It '<Id> holds only a change to the hard limits for the owner''s yes' -ForEach @(
            # The owner's policy of 2026-11-29: the parts he didn't adopt in his words (his yes holding while the change
            # stays as he saw it, and the ask before weakening a required CI check) were proposals GIT-008 and SEC-026, agent rules since ADR-0103.
            # ADR-0103: both are agent rules, in their own file, and speak to whoever develops the app.
            @{ Id = 'GIT-003'; File = 'agent-rules.md'; Holds = 'merges only on the developer''s yes for that PR' }
            @{ Id = 'SEC-003'; File = 'agent-rules.md'; Holds = 'removing or weakening a secret scan' }
        ) {
            $path = Join-Path $repoRoot 'docs' 'standards' $File
            $path | Should -Exist
            $frontMatter = Read-FrontMatter -Path $path
            $statement = "$((@($frontMatter['rules'] | Where-Object { $_['id'] -eq $Id })[0])['statement'])"

            $statement | Should -Match 'change to the hard limits'
            $statement | Should -Match $Holds
            $statement | Should -Not -Match 'change to the (guardrails|floor)'
        }
    }

    Context 'code review instructions' {
        BeforeAll {
            $script:reviewPath = Join-Path $repoRoot '.github' 'instructions' 'code-review.instructions.md'
        }

        It 'apply to every file, for code review only' {
            $script:reviewPath | Should -Exist
            $frontMatter = Read-FrontMatter -Path $script:reviewPath

            "$($frontMatter['applyTo'])" | Should -Be '**'
            "$($frontMatter['excludeAgent'])" | Should -Be 'cloud-agent'
        }

        It 'rank findings as Blocking, Should fix and Consider' {
            $text = if (Test-Path -LiteralPath $script:reviewPath) { Get-Content -Raw -LiteralPath $script:reviewPath } else { '' }
            foreach ($rank in 'Blocking', 'Should fix', 'Consider') { $text | Should -Match "\*\*$rank\*\*" }
        }

        # In a public repo a pin by SHA can resolve to a fork's commit, so a full SHA alone isn't enough (ADR-0031).
        It 'require a kit release tag to point to a changed kit pin' {
            $text = if (Test-Path -LiteralPath $script:reviewPath) { Get-Content -Raw -LiteralPath $script:reviewPath } else { '' }
            $text | Should -Match 'release tag'
            $text | Should -Match ([regex]::Escape('gh api repos/DerekFoulk/dotnet-agent-kit/commits/<tag> --jq .sha'))
        }

        # ADR-0067: DOD-003 names the reviewer agent and its checklist. No tool makes an agent run the reviewer, so every
        # part of DOD-003 is advisory.
        It 'are what DOD-003''s reviewer agent uses' {
            $frontMatter = Read-FrontMatter -Path (Join-Path $repoRoot 'docs' 'standards' 'definition-of-done.md')
            $rule = @($frontMatter['rules'] | Where-Object { $_['id'] -eq 'DOD-003' })[0]

            "$($rule['statement'])" | Should -Match 'reviewer agent'
            "$($rule['statement'])" | Should -Match ([regex]::Escape('docs/code-review.md'))
            @(@($rule['enforcement']) | Where-Object { "$($_['kind'])" -ne 'advisory' }).Count | Should -Be 0
        }

        # ADR-0067: the reviewer agent's rounds come before the PR opens, and a merge waits for a clean one at the head.
        It 'are reviewed by the reviewer agent in finish-work, whose clean round on the head commit a merge needs' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'finish-work' 'SKILL.md')
            $review = [regex]::Match($skill, '(?s)## 2\.(.*?)(?=\r?\n## )').Groups[1].Value
            $merge = [regex]::Match($skill, '(?s)## 5\.(.*?)(?=\r?\n## )').Groups[1].Value

            $review | Should -Match 'Run the `reviewer` subagent.*before the PR opens'
            $merge | Should -Match 'The latest `reviewer` round is on that head commit,\*\* with no unanswered blocking or should-fix finding'
        }

        # The reviewer's round on finish-work step 5. A merge condition that drops "clean" lets an agent merge past an open
        # blocking finding, so both copies pin it (the reviewer agent's review of this change, ADR-0067).
        It 'are what AGENTS.md "Working modes" holds a merge to: a clean reviewer round on the head commit' {
            $agents = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'AGENTS.md')
            $modes = [regex]::Match($agents, '(?s)## Working modes(.*?)(?=\r?\n## )').Groups[1].Value

            $modes | Should -Match 'the latest `reviewer` round on that commit has no unanswered blocking or should-fix finding'
        }

        It 'are what start-work''s plan review uses: the reviewer agent reviews a non-trivial plan' {
            $skill = Get-Content -Raw -LiteralPath (Join-Path $repoRoot '.claude' 'skills' 'start-work' 'SKILL.md')
            $step = [regex]::Match($skill, '(?m)^5\. \*\*Review the plan\*\*.*$').Value

            $step | Should -Match 'run the `reviewer` on the plan'
        }

        # A plan is posted in chat, before any code: no code review sees it, so the rules credit start-work's plan
        # review, which the reviewer agent runs (ADR-0067), never code review.
        # ARC-006 is a proposal since the owner's policy of 2026-11-29, with no enforcement; TST-002, adopted in ADR-0103's
        # sort, credits start-work's plan review.
        It 'aren''t said to check the plan in <Id>' -ForEach @(
            @{ Id = 'DAT-001'; File = 'data.md' }
            @{ Id = 'TST-002'; File = 'testing.md' }
        ) {
            $frontMatter = Read-FrontMatter -Path (Join-Path $repoRoot 'docs' 'standards' $File)
            $rule = @($frontMatter['rules'] | Where-Object { $_['id'] -eq $Id })[0]
            $how = @(@($rule['enforcement']) | ForEach-Object { "$($_['how'])" }) -join ' '

            $how | Should -Match 'start-work'
            $how | Should -Not -Match 'code review'
        }

        # ADR-0067: Copilot code review is off, so the read-only reviewer agent is back, and it works from the same
        # checklist Copilot would read (CRF-003: one source for what a review looks for).
        It 'are what the read-only reviewer agent reviews against' {
            $agentPath = Join-Path $repoRoot '.claude' 'agents' 'reviewer.md'
            $agentPath | Should -Exist
            $frontMatter = Read-FrontMatter -Path $agentPath

            foreach ($tool in 'Edit', 'Write', 'NotebookEdit') { "$($frontMatter['disallowedTools'])" | Should -Match "\b$tool\b" }
            $text = Get-Content -Raw -LiteralPath $agentPath
            $text | Should -Match ([regex]::Escape('docs/code-review.md'))
            # It keeps Bash and PowerShell, so this rule is what keeps it from committing or resetting from the shell.
            $text | Should -Match ([regex]::Escape("- **Don't change anything.**"))
        }
    }

    Context 'skills' {
        BeforeDiscovery {
            # Every skill folder: the kit's own and the curated ones from dotnet/skills (ADR-0042).
            $skillFolders = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot '..' '..' '.claude' 'skills') -Directory |
                    ForEach-Object { @{ Skill = $_.Name } })
            $kitSkills = @('start-work', 'plan-checklist', 'tdd-cycle', 'write-adr', 'finish-work', 'address-review', 'new-app',
                'discover-guidance', 'source-a-rule', 'recheck-sources')
        }

        It 'has the kit''s <Skill> skill' -ForEach @($kitSkills | ForEach-Object { @{ Skill = $_ } }) {
            Join-Path $repoRoot '.claude' 'skills' $Skill 'SKILL.md' | Should -Exist
        }

        # A skill taken out of tools/dotnet-skills.json would otherwise stay behind: unpinned, unchecked, and still
        # copied into every app.
        It 'has no skill folder besides the kit''s own and the curated ones in tools/dotnet-skills.json' -ForEach @(@{ KitSkills = $kitSkills }) {
            $lock = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'tools' 'dotnet-skills.json') | ConvertFrom-Json -AsHashtable
            $expected = @($KitSkills) + @($lock['skills'] | ForEach-Object { $_['name'] }) | Sort-Object
            $folders = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot '.claude' 'skills') -Directory | ForEach-Object Name | Sort-Object)

            $folders | Should -Be $expected
        }

        # Claude Code truncates description + when_to_use at 1,536 characters. The reviewer recalled a
        # 1,024 cap in the Agent Skills spec that Visual Studio and VS Code follow (not verified), so the
        # test uses the stricter number.
        It 'names the <Skill> skill after its folder, with a description under 1,024 characters' -ForEach $skillFolders {
            $path = Join-Path $repoRoot '.claude' 'skills' $Skill 'SKILL.md'
            $path | Should -Exist
            $frontMatter = Read-FrontMatter -Path $path

            $frontMatter['name'] | Should -Be $Skill
            "$($frontMatter['description'])".Length | Should -BeGreaterThan 0
            "$($frontMatter['description'])".Length | Should -BeLessThan 1024
        }

        # Claude Code lists every skill's description in each session and drops descriptions once the listing passes
        # 1% of the context window (code.claude.com/docs/en/skills, "Skill descriptions are cut short"). On a
        # 200,000-token window at about four characters a token, that's 8,000 characters; the exact count Claude Code
        # uses isn't verified. Adding a skill may mean taking one out (ADR-0042, docs/dotnet-skills.md). That doc states
        # the totals, and DotnetSkills.Tests.ps1 checks them, so changing any skill's description means updating it.
        It 'keeps every skill''s description together within 8,000 characters' {
            $total = 0
            foreach ($file in Get-ChildItem -LiteralPath (Join-Path $repoRoot '.claude' 'skills') -Directory) {
                $total += "$((Read-FrontMatter -Path (Join-Path $file.FullName 'SKILL.md'))['description'])".Length
            }

            $total | Should -BeGreaterThan 0
            $total | Should -BeLessOrEqual 8000 -Because 'Claude Code drops descriptions past its listing budget'
        }
    }
}
