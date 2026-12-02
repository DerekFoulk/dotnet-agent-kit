#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }, @{ ModuleName = 'powershell-yaml'; ModuleVersion = '0.4.12' }

Describe 'Build-AgentRules.ps1' {
    BeforeAll {
        . (Join-Path $PSScriptRoot '..' 'Build-AgentRules.ps1')

        function New-Rule {
            param([string] $Id, [string] $Statement, [string] $Status = 'accepted', [string[]] $Paths = @('**'), [object] $Scope = 'core', [string] $Strength = 'must')
            [ordered]@{
                id = $Id; statement = $Statement; why = 'Because.'; layer = 'owner'; status = $Status; strength = $Strength
                sources = @('owner, 2026-11-01'); enforcement = 'advisory: test'; scope = $Scope; paths = $Paths
            }
        }

        function New-StandardsFile {
            param([string] $Topic, [string] $Title, [object[]] $Rules)
            $frontMatter = ConvertTo-Yaml ([ordered]@{ topic = $Topic; rules = $Rules })
            Set-Content -Path (Join-Path $script:standards "$Topic.md") -Value "---`n$frontMatter---`n`n# $Title`n`nPeople text.`n"
        }

        function Get-File([string] $Path) {
            $file = Get-AgentRuleFile -StandardsPath $script:standards | Where-Object Path -EQ $Path
            if ($file) { $file } else { [pscustomobject]@{ Path = $Path; Content = '' } }
        }
    }

    BeforeEach {
        $script:standards = Join-Path $TestDrive "standards-$(New-Guid)"
        New-Item -ItemType Directory -Path $script:standards | Out-Null
    }

    Context 'Claude Code rules' {
        It 'writes always-on rules to .claude/rules/TOPIC.md with no paths front matter' {
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @(
                (New-Rule -Id 'GIT-001' -Statement 'Merge with a merge commit.')
                (New-Rule -Id 'GIT-002' -Statement 'Use GitHub Flow.')
            )

            $content = (Get-File '.claude/rules/git.md').Content

            $content | Should -Not -Match '^---'
            $content | Should -Match '(?m)^# Git$'
            $content | Should -Match '(?m)^- GIT-001 \(must\): Merge with a merge commit\.$'
            $content | Should -Match '(?m)^- GIT-002 \(must\): Use GitHub Flow\.$'
        }

        It 'writes each path-scoped rule to .claude/rules/TOPIC-ID.md with only its own paths' {
            New-StandardsFile -Topic 'code-style' -Title 'Code style' -Rules @(
                (New-Rule -Id 'STY-001' -Statement 'Follow the baseline.' -Paths @('**/*.cs', '.editorconfig'))
                (New-Rule -Id 'STY-002' -Statement 'Never use var.' -Paths @('**/*.cs'))
            )

            $first = (Get-File '.claude/rules/code-style-sty-001.md').Content
            $second = (Get-File '.claude/rules/code-style-sty-002.md').Content

            $first | Should -Match "(?s)^---`npaths:`n  - '\*\*/\*\.cs'`n  - '\.editorconfig'`n---`n"
            $first | Should -Match '(?m)^- STY-001 \(must\): Follow the baseline\.$'
            $first | Should -Not -Match 'STY-002'
            $second | Should -Match "(?s)^---`npaths:`n  - '\*\*/\*\.cs'`n---`n"
            $second | Should -Match '(?m)^- STY-002 \(must\): Never use var\.$'
            Get-AgentRuleFile -StandardsPath $script:standards | Where-Object Path -EQ '.claude/rules/code-style.md' | Should -BeNullOrEmpty
        }

        It 'groups path-scoped rules with the same paths into one file, named after the first' {
            New-StandardsFile -Topic 'testing' -Title 'Testing' -Rules @(
                (New-Rule -Id 'TST-003' -Statement 'Every kind.' -Paths @('**/*.csproj', 'tests/**'))
                (New-Rule -Id 'TST-007' -Statement 'Same paths.' -Paths @('tests/**', '**/*.csproj'))
            )

            $content = (Get-File '.claude/rules/testing-tst-003.md').Content

            $content | Should -Match '(?m)^- TST-003 \(must\): Every kind\.$'
            $content | Should -Match '(?m)^- TST-007 \(must\): Same paths\.$'
            Get-AgentRuleFile -StandardsPath $script:standards | Where-Object Path -EQ '.claude/rules/testing-tst-007.md' | Should -BeNullOrEmpty
        }

        It 'escapes a single quote in a path' {
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @((New-Rule -Id 'GIT-009' -Statement 'Odd path.' -Paths @("docs/it's/**")))

            (Get-File '.claude/rules/git-git-009.md').Content | Should -Match "(?m)^  - 'docs/it''s/\*\*'$"
            (Get-File '.github/instructions/git-git-009.instructions.md').Content | Should -Match "(?m)^applyTo: 'docs/it''s/\*\*'$"
        }

        It 'leaves out a retired rule, which isn''t in force' -ForEach @(
            @{ Status = 'retired' }
        ) {
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @(
                (New-Rule -Id 'GIT-001' -Statement 'In force.')
                (New-Rule -Id 'GIT-003' -Statement 'Not in force.' -Status $Status)
            )

            (Get-File '.claude/rules/git.md').Content | Should -Not -Match 'GIT-003'
        }

        # ADR-0090: every rule in force goes to the agents, should and consider rules too, each line with its strength, so
        # an agent and the reviewer know how strongly it applies.
        It 'writes a <Strength> rule with its strength' -ForEach @(@{ Strength = 'should' }, @{ Strength = 'consider' }) {
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @((New-Rule -Id 'GIT-004' -Statement 'Advice.' -Strength $Strength))

            (Get-File '.claude/rules/git.md').Content | Should -Match "(?m)^- GIT-004 \($Strength\): Advice\.$"
        }

        # ADR-0090 decision 17 (the owner, 2026-11-29): the carried-over rules' origins are traced, so the "must for now,
        # origin not yet traced" label is gone, and every rule is written with its plain strength, whatever records the
        # owner's approval.
        It 'writes a must rule as plain must, whether its origin or ratified records the approval, in <Where>' -ForEach @(
            @{ Where = 'the Claude Code rules'; Path = '.claude/rules/git.md' }
            @{ Where = 'the Copilot instructions'; Path = '.github/instructions/git.instructions.md' }
        ) {
            $traced = New-Rule -Id 'GIT-001' -Statement 'Merge.'
            $traced['origin'] = @([ordered]@{ part = 'Merge'; by = 'owner'; words = 'Merge.'; said = '2026-11-01, here' })
            $carried = New-Rule -Id 'GIT-002' -Statement 'Branch.'
            $carried['ratified'] = 'ADR-0090'
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @($traced, $carried)

            $content = (Get-File $Path).Content
            $content | Should -Match '(?m)^- GIT-001 \(must\): Merge\.$'
            $content | Should -Match '(?m)^- GIT-002 \(must\): Branch\.$'
            $content | Should -Not -Match 'origin not yet traced'
        }

        It 'writes no file for a topic with no rules in force' {
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @((New-Rule -Id 'GIT-003' -Statement 'Retired.' -Status 'retired'))

            @(Get-AgentRuleFile -StandardsPath $script:standards).Count | Should -Be 0
        }

        It 'marks each file as generated from its standard' {
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @((New-Rule -Id 'GIT-001' -Statement 'Merge.'))

            (Get-File '.claude/rules/git.md').Content | Should -Match '<!-- Generated by Build-AgentRules\.ps1 from docs/standards/git\.md\. Do not edit'
        }
    }

    # Rules audit (cleanup step 4): AGENTS.md's Git and "Done means" sections copied rules by hand and drifted (GIT-004's
    # types, DOD-002), so a marked block in them is filled from the standard instead (CRF-003, ADR-0065).
    Context 'rule blocks in AGENTS.md' {
        BeforeAll {
            $script:open = '<!-- rules from docs/standards/git.md: generated by Build-AgentRules.ps1; edit the standard, then regenerate -->'
        }

        It 'fills a block with its standard''s rules in force, in order, and leaves the text around it alone' {
            Get-Command Update-RuleBlock -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty -Because 'the script fills the blocks'
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @(
                (New-Rule -Id 'GIT-001' -Statement 'Merge with a merge commit.')
                (New-Rule -Id 'GIT-002' -Statement 'Not yet.' -Status 'proposed')
                (New-Rule -Id 'GIT-003' -Statement 'Never force-push.' -Paths @('src/**'))
            )
            $text = "## Git`n`n$script:open`n- GIT-001: an old copy.`n<!-- end rules -->`n`nHand-written note.`n"

            $filled = Update-RuleBlock -Text $text -StandardsPath $script:standards

            $filled | Should -BeExactly "## Git`n`n$script:open`n- GIT-001 (must): Merge with a merge commit.`n- GIT-003 (must): Never force-push.`n<!-- end rules -->`n`nHand-written note.`n"
        }

        # ADR-0090 decision 17: AGENTS.md's blocks write the plain strength too.
        It 'writes a rule that was carried over by ADR-0090 as plain must' {
            $carried = New-Rule -Id 'GIT-001' -Statement 'Merge.'
            $carried['ratified'] = 'ADR-0090'
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @($carried)

            $filled = Update-RuleBlock -Text "$script:open`n<!-- end rules -->`n" -StandardsPath $script:standards

            $filled | Should -Match '(?m)^- GIT-001 \(must\): Merge\.$'
        }

        # AGENTS.md's "Generated files" note quotes the marker in a sentence; only a marker that starts a line opens a block.
        It 'leaves the marker alone where text quotes it mid-line' {
            Get-Command Update-RuleBlock -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty -Because 'the script fills the blocks'
            $text = "The blocks between ``<!-- rules from docs/standards/... -->`` and ``<!-- end rules -->`` are generated.`n"

            { $script:quoted = Update-RuleBlock -Text $text -StandardsPath $script:standards } | Should -Not -Throw
            $script:quoted | Should -BeExactly $text
        }

        It 'leaves text with no block as it is' {
            Get-Command Update-RuleBlock -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty -Because 'the script fills the blocks'
            Update-RuleBlock -Text "# Agent instructions`n" -StandardsPath $script:standards | Should -BeExactly "# Agent instructions`n"
        }

        It 'refuses a block that <Case>' -ForEach @(
            @{ Case = 'names a standard that doesn''t exist'; Text = "<!-- rules from docs/standards/nope.md: generated -->`n<!-- end rules -->`n"; Message = '*nope.md*' }
            @{ Case = 'is never closed'; Text = "<!-- rules from docs/standards/git.md: generated -->`n- GIT-001: x`n"; Message = '*end rules*' }
            # Copilot's review of PR #68: a search for the closer anywhere took one quoted in a sentence, or the next
            # block's, and regenerating deleted the hand-written text between (AGENTS.md's "Always ask" among it).
            @{ Case = 'is never closed, before a sentence quoting the closer'; Text = "<!-- rules from docs/standards/git.md: generated -->`n- GIT-001: x`n`n## Always ask`n`nBlocks end at ``<!-- end rules -->``.`n"; Message = '*end rules*' }
            @{ Case = 'is never closed, before another block'; Text = "<!-- rules from docs/standards/git.md: generated -->`n- GIT-001: x`n`n## Always ask`n`n<!-- rules from docs/standards/git.md: generated -->`n<!-- end rules -->`n"; Message = '*end rules*' }
        ) {
            Get-Command Update-RuleBlock -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty -Because 'the script fills the blocks'
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @((New-Rule -Id 'GIT-001' -Statement 'Merge.'))

            { Update-RuleBlock -Text $Text -StandardsPath $script:standards } | Should -Throw $Message
        }
    }

    Context 'Copilot repository instructions' {
        It 'copies AGENTS.md into .github/copilot-instructions.md under a generated marker' {
            $agents = Join-Path $TestDrive "AGENTS-$(New-Guid).md"
            Set-Content -Path $agents -Value "# Agent instructions`n`nRun the tests first.`n"

            $file = Get-CopilotInstructionsFile -AgentsPath $agents

            $file.Path | Should -Be '.github/copilot-instructions.md'
            $file.Content | Should -Match '^<!-- Generated by Build-AgentRules\.ps1 from AGENTS\.md\. Do not edit'
            # App repos keep the script in .kit/tools, so the marker names no folder (ADR-0032).
            $file.Content | Should -Not -Match '^<!--[^
]*tools/'
            $file.Content | Should -Match "(?s)# Agent instructions`n`nRun the tests first\.`n$"
        }
    }

    # ADR-0064: Copilot code review reads path-specific instructions from .github/instructions/. Apps rebuild that
    # folder with their own copy of this script, so the review instructions are generated there from one source too.
    Context 'Copilot code review instructions' {
        It 'turns docs/code-review.md into code-review instructions for every file, for code review only' {
            Get-Command Get-CodeReviewInstructionsFile -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty -Because 'the script builds them'
            $source = Join-Path $TestDrive "code-review-$(New-Guid).md"
            Set-Content -Path $source -Value "# Code review`n`nRank every finding.`n"

            $file = Get-CodeReviewInstructionsFile -SourcePath $source

            $file.Path | Should -Be '.github/instructions/code-review.instructions.md'
            $file.Content | Should -Match "^---`napplyTo: '\*\*'`nexcludeAgent: 'cloud-agent'`n---`n"
            $file.Content | Should -Match '<!-- Generated by Build-AgentRules\.ps1 from docs/code-review\.md\. Do not edit'
            $file.Content | Should -Match "(?s)# Code review`n`nRank every finding\.`n$"
        }
    }

    # ADR-0084: an app gets the core ruleset and the rulesets of its app types, as its docs/app-profile.md lists
    # them; the kit, and an app whose profile names none, get every rule.
    Context 'app types' {
        BeforeAll {
            function New-TypedStandards {
                Set-Content -Path (Join-Path $script:standards 'app-types.yml') -Value @'
types:
  - { id: web-api, name: ASP.NET Core Web API, docs: 'https://learn.microsoft.com/aspnet/core/web-api/' }
  - { id: maui, name: .NET MAUI, docs: 'https://learn.microsoft.com/dotnet/maui/' }
  - { id: blazor, name: Blazor Web App, docs: 'https://learn.microsoft.com/aspnet/core/blazor/' }
'@
                New-StandardsFile -Topic 'data' -Title 'Data' -Rules @(
                    (New-Rule -Id 'DAT-001' -Statement 'Everywhere.')
                    (New-Rule -Id 'DAT-002' -Statement 'Web only.' -Scope @('web-api'))
                    (New-Rule -Id 'DAT-003' -Statement 'MAUI and Blazor.' -Scope @('maui', 'blazor'))
                )
            }
        }

        It 'keeps the common rules and those of the app''s types, and leaves out the rest' {
            New-TypedStandards

            $content = (Get-AgentRuleFile -StandardsPath $script:standards -AppType 'maui' | Where-Object Path -EQ '.claude/rules/data.md').Content

            $content | Should -Match '(?m)^- DAT-001 \(must\): Everywhere\.$'
            $content | Should -Match '(?m)^- DAT-003 \(must\): MAUI and Blazor\.$'
            $content | Should -Not -Match 'DAT-002'
        }

        It 'keeps every rule when no app types are given' {
            New-TypedStandards

            $content = (Get-File '.claude/rules/data.md').Content

            $content | Should -Match 'DAT-001'
            $content | Should -Match 'DAT-002'
            $content | Should -Match 'DAT-003'
        }

        It 'reads the app types from the app''s profile' {
            $root = Join-Path $TestDrive "repo-$(New-Guid)"
            New-Item -ItemType Directory -Path (Join-Path $root 'docs') | Out-Null
            Set-Content -Path (Join-Path $root 'docs' 'app-profile.md') -Value "# App profile: X`n`n## App types`n`nApp types: web-api, maui`n"

            Get-AppType -RepoRoot $root -Known 'web-api', 'maui', 'blazor' | Should -Be @('web-api', 'maui')
        }

        It 'returns no app types for <Case>, so every rule applies' -ForEach @(
            @{ Case = 'a repo with no profile, such as the kit'; Profile = $null }
            @{ Case = 'a profile made before app types'; Profile = "# App profile: X`n`n## Choices`n" }
        ) {
            $root = Join-Path $TestDrive "repo-$(New-Guid)"
            New-Item -ItemType Directory -Path (Join-Path $root 'docs') | Out-Null
            if ($Profile) { Set-Content -Path (Join-Path $root 'docs' 'app-profile.md') -Value $Profile }

            Get-AppType -RepoRoot $root -Known 'web-api' | Should -BeNullOrEmpty
        }

        It 'throws for an app type the kit doesn''t know' {
            $root = Join-Path $TestDrive "repo-$(New-Guid)"
            New-Item -ItemType Directory -Path (Join-Path $root 'docs') | Out-Null
            Set-Content -Path (Join-Path $root 'docs' 'app-profile.md') -Value "App types: web-api, silverlight`n"

            { Get-AppType -RepoRoot $root -Known 'web-api', 'maui' } | Should -Throw "*silverlight*"
        }

        # ADR-0090 decision 8: an app gets only the rules whose when holds for it; a condition its profile answers
        # unknown, or doesn't answer, holds.
        It 'leaves out a rule whose when the app profile answers no, and keeps it when the answer is <Answer>' -ForEach @(
            @{ Answer = 'yes'; Line = 'Conditions: has-sign-in=yes' }
            @{ Answer = 'unknown'; Line = 'Conditions: has-sign-in=unknown' }
            @{ Answer = 'missing'; Line = 'Conditions: has-database=no' }
        ) {
            $signIn = New-Rule -Id 'SEC-008' -Statement 'Sign in with OIDC.'
            $signIn['when'] = @('has-sign-in')
            New-StandardsFile -Topic 'security' -Title 'Security' -Rules @($signIn)
            $no = Join-Path $TestDrive "profile-$(New-Guid).md"
            Set-Content -Path $no -Value "App types: web-api`nConditions: has-sign-in=no`n"
            $other = Join-Path $TestDrive "profile-$(New-Guid).md"
            Set-Content -Path $other -Value "App types: web-api`n$Line`n"

            $without = Get-AgentRuleFile -StandardsPath $script:standards -AppProfile (Read-AppProfile -Path $no) | Where-Object Path -EQ '.claude/rules/security.md'
            $with = (Get-AgentRuleFile -StandardsPath $script:standards -AppProfile (Read-AppProfile -Path $other) | Where-Object Path -EQ '.claude/rules/security.md').Content

            $without | Should -BeNullOrEmpty
            $with | Should -Match 'SEC-008'
        }

        It 'gives a MAUI app no web-only rule when it builds' {
            Mock Write-Host {}
            $root = Join-Path $TestDrive "repo-$(New-Guid)"
            $script:standards = Join-Path $root 'docs' 'standards'
            New-Item -ItemType Directory -Path $script:standards | Out-Null
            Set-Content -Path (Join-Path $root 'AGENTS.md') -Value "# Agent instructions`n"
            Set-Content -Path (Join-Path $root 'docs' 'app-profile.md') -Value "App types: maui`n"
            New-TypedStandards

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            Get-Content -Raw (Join-Path $root '.claude' 'rules' 'data.md') | Should -Not -Match 'DAT-002'
        }
    }

    # ADR-0084: each ruleset's ADR lists its rules in a generated block, so the list can't drift from the standards.
    Context 'ruleset blocks in ADRs' {
        BeforeAll {
            function New-RulesetStandards {
                Set-Content -Path (Join-Path $script:standards 'app-types.yml') -Value @'
types:
  - { id: web-api, name: ASP.NET Core Web API, docs: 'https://learn.microsoft.com/aspnet/core/web-api/' }
  - { id: maui, name: .NET MAUI, docs: 'https://learn.microsoft.com/dotnet/maui/' }
'@
                New-StandardsFile -Topic 'data' -Title 'Data' -Rules @(
                    (New-Rule -Id 'DAT-001' -Statement 'Everywhere.')
                    (New-Rule -Id 'DAT-002' -Statement 'Web only.' -Scope @('web-api'))
                    (New-Rule -Id 'DAT-003' -Statement 'MAUI, a should.' -Scope @('maui', 'web-api') -Strength 'should')
                    (New-Rule -Id 'DAT-004' -Statement 'Retired.' -Scope @('maui') -Status 'retired')
                )
            }
        }

        It 'fills a type''s block with every rule in force naming it, with its strength, and leaves the text around it alone' {
            New-RulesetStandards
            $text = "# ADR`n`n<!-- ruleset: maui -->`nold`n<!-- end ruleset -->`n`nAfter.`n"

            $filled = Update-RulesetBlock -Text $text -StandardsPath $script:standards

            $filled | Should -Match '(?m)^- \[DAT-003\]\(\.\./standards/data\.md\) \(should\): MAUI, a should\.$'
            $filled | Should -Not -Match 'DAT-001|DAT-002|DAT-004|old'
            $filled | Should -Match '(?m)^After\.$'
        }

        # ADR-0090 decision 17: the ruleset ADRs write the plain strength too.
        It 'writes a rule that was carried over by ADR-0090 as plain must, in a ruleset''s block' {
            New-RulesetStandards
            $rules = (Read-FrontMatter -Path (Join-Path $script:standards 'data.md'))['rules']
            foreach ($rule in $rules | Where-Object { $_['id'] -eq 'DAT-001' }) { $rule['ratified'] = 'ADR-0090' }
            New-StandardsFile -Topic 'data' -Title 'Data' -Rules @($rules)

            $filled = Update-RulesetBlock -Text "<!-- ruleset: core -->`n<!-- end ruleset -->`n" -StandardsPath $script:standards

            $filled | Should -Match '(?m)^- \[DAT-001\]\(\.\./standards/data\.md\) \(must\): Everywhere\.$'
        }

        It 'fills the core ruleset''s block with the rules for every type' {
            New-RulesetStandards

            $filled = Update-RulesetBlock -Text "<!-- ruleset: core -->`n<!-- end ruleset -->`n" -StandardsPath $script:standards

            $filled | Should -Match '(?m)^- \[DAT-001\]\(\.\./standards/data\.md\) \(must\): Everywhere\.$'
            $filled | Should -Not -Match 'DAT-002|DAT-003'
        }

        It 'refuses a block for a type app-types.yml doesn''t list' {
            New-RulesetStandards

            { Update-RulesetBlock -Text "<!-- ruleset: silverlight -->`n<!-- end ruleset -->`n" -StandardsPath $script:standards } | Should -Throw '*silverlight*'
        }

        # Review of the branch: an opener with no end line left the block unfilled, and -Check passed.
        It 'refuses a ruleset block with no end line' {
            New-RulesetStandards

            { Update-RulesetBlock -Text "<!-- ruleset: maui -->`nold`n" -StandardsPath $script:standards } | Should -Throw '*ruleset*maui*end ruleset*'
        }

        It 'fills an ADR''s block when it builds, and -Check finds it stale' {
            Mock Write-Host {}
            $root = Join-Path $TestDrive "repo-$(New-Guid)"
            $script:standards = Join-Path $root 'docs' 'standards'
            New-Item -ItemType Directory -Path $script:standards, (Join-Path $root 'docs' 'adr') | Out-Null
            Set-Content -Path (Join-Path $root 'AGENTS.md') -Value "# Agent instructions`n"
            New-RulesetStandards
            $adr = Join-Path $root 'docs' 'adr' '0089-maui-ruleset.md'
            Set-Content -Path $adr -Value "# ADR-0089`n`n<!-- ruleset: maui -->`n<!-- end ruleset -->`n" -NoNewline

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0
            Get-Content -Raw $adr | Should -Match 'DAT-003'
            Set-Content -Path $adr -Value "# ADR-0089`n`n<!-- ruleset: maui -->`n<!-- end ruleset -->`n" -NoNewline
            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 1
        }
    }

    Context 'runner' {
        BeforeAll {
            function New-Repo {
                $root = Join-Path $TestDrive "repo-$(New-Guid)"
                $script:standards = Join-Path $root 'docs' 'standards'
                New-Item -ItemType Directory -Path $script:standards | Out-Null
                Set-Content -Path (Join-Path $root 'AGENTS.md') -Value "# Agent instructions`n"
                New-StandardsFile -Topic 'git' -Title 'Git' -Rules @((New-Rule -Id 'GIT-001' -Statement 'Merge.'))
                $root
            }
        }

        BeforeEach {
            Mock Write-Host {}
        }

        It 'writes every generated file and returns 0' {
            $root = New-Repo

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            Join-Path $root '.claude' 'rules' 'git.md' | Should -Exist
            Join-Path $root '.github' 'instructions' 'git.instructions.md' | Should -Exist
            Join-Path $root '.github' 'copilot-instructions.md' | Should -Exist
        }

        # ADR-0090: a gate reads its rule's strength, scope and when, so it fails a must, warns on a should, and skips an
        # app the rule doesn't apply to.
        It 'writes every rule''s strength, scope and when to tools/rule-strength.json, sorted by id, and -Check finds it stale' {
            $root = New-Repo
            $later = New-Rule -Id 'GIT-002' -Statement 'Later.' -Scope @('web-api', 'blazor')
            $later['strength'] = 'should'; $later['when'] = @('has-sign-in')
            $gone = New-Rule -Id 'GIT-003' -Statement 'Gone.' -Status 'retired'
            $gone.Remove('strength')
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @($later, (New-Rule -Id 'GIT-001' -Statement 'Merge.'), $gone)
            New-StandardsFile -Topic 'architecture' -Title 'Architecture' -Rules @((New-Rule -Id 'ARC-009' -Statement 'No empty projects.'))
            $path = Join-Path $root 'tools' 'rule-strength.json'

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            $path | Should -Exist
            $text = Get-Content -Raw -LiteralPath $path
            $json = $text | ConvertFrom-Json -AsHashtable
            @($json.Keys) | Should -Be @('ARC-009', 'GIT-001', 'GIT-002', 'GIT-003')
            $json['GIT-001'] | ConvertTo-Json -Compress | Should -BeExactly '{"strength":"must","scope":["core"],"when":[]}'
            $json['GIT-002'] | ConvertTo-Json -Compress | Should -BeExactly '{"strength":"should","scope":["web-api","blazor"],"when":["has-sign-in"]}'
            $json['GIT-003'] | ConvertTo-Json -Compress | Should -BeExactly '{"strength":"retired","scope":["core"],"when":[]}'
            Set-Content -LiteralPath $path -Value ($text -replace '"should"', '"must"') -NoNewline
            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 1
            Should -Invoke Write-Host -ParameterFilter { "$Object" -match 'out of date: tools/rule-strength\.json' }
        }

        # ADR-0090 decision 17 (the owner, 2026-11-29): a proposal has no gate, so a check that still reports its ID skips
        # it with a notice; its entry says so, with the scope it names (core when it names none).
        It 'writes each proposal in docs/proposals to tools/rule-strength.json with the strength proposal' {
            $root = New-Repo
            $proposals = Join-Path $root 'docs' 'proposals'
            New-Item -ItemType Directory -Path $proposals | Out-Null
            $frontMatter = ConvertTo-Yaml ([ordered]@{ topic = 'security'; proposals = @(
                        [ordered]@{ id = 'SEC-001'; statement = 'No secrets in the repo.'; strength = 'must'; origin = @([ordered]@{ part = 'p'; by = 'agent'; proposed = '2026-11-01, PR 2' }) }
                        [ordered]@{ id = 'SEC-011'; statement = 'Cap request bodies.'; strength = 'should'; scope = @('web-api'); origin = @([ordered]@{ part = 'p'; by = 'agent'; proposed = '2026-11-01, PR 2' }) }
                    ) })
            Set-Content -Path (Join-Path $proposals 'security.md') -Value "---`n$frontMatter---`n`n# Security proposals`n"

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            $json = Get-Content -Raw -LiteralPath (Join-Path $root 'tools' 'rule-strength.json') | ConvertFrom-Json -AsHashtable
            @($json.Keys) | Should -Be @('GIT-001', 'SEC-001', 'SEC-011')
            $json['SEC-001'] | ConvertTo-Json -Compress | Should -BeExactly '{"strength":"proposal","scope":["core"],"when":[]}'
            $json['SEC-011'] | ConvertTo-Json -Compress | Should -BeExactly '{"strength":"proposal","scope":["web-api"],"when":[]}'
            Get-Content -Raw -LiteralPath (Join-Path $root '.claude' 'rules' 'security.md') -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        }

        # A proposal keeps the id of the rule it came from, which leaves docs/standards; one id in both would leave a
        # check unable to tell whether its finding fails or skips (review round 3 of PR 169).
        It 'stops when a proposal has the id of a rule' {
            $root = New-Repo
            $proposals = Join-Path $root 'docs' 'proposals'
            New-Item -ItemType Directory -Path $proposals | Out-Null
            $frontMatter = ConvertTo-Yaml ([ordered]@{ topic = 'git'; proposals = @(
                        [ordered]@{ id = 'GIT-001'; statement = 'Merge.'; strength = 'must'; origin = @([ordered]@{ part = 'p'; by = 'agent'; proposed = '2026-11-01, PR 2' }) }
                    ) })
            Set-Content -Path (Join-Path $proposals 'git.md') -Value "---`n$frontMatter---`n`n# Git proposals`n"

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 1

            Should -Invoke Write-Host -ParameterFilter { "$Object" -match 'Proposal GIT-001 has the id of a rule or another proposal' }
            Join-Path $root 'tools' 'rule-strength.json' | Should -Not -Exist
        }

        It 'writes a rule''s diagnostics to tools/rule-strength.json when it lists any' {
            $root = New-Repo
            $listed = New-Rule -Id 'STY-007' -Statement 'Naming.' -Strength 'should'
            $listed['diagnostics'] = @('IDE0063', 'IDE0047')
            New-StandardsFile -Topic 'code-style' -Title 'Code style' -Rules @($listed)

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            $json = Get-Content -Raw -LiteralPath (Join-Path $root 'tools' 'rule-strength.json') | ConvertFrom-Json -AsHashtable
            $json['STY-007'] | ConvertTo-Json -Compress | Should -BeExactly '{"strength":"should","scope":["core"],"when":[],"diagnostics":["IDE0063","IDE0047"],"layer":"owner"}'
            $json['GIT-001'].Contains('diagnostics') | Should -BeFalse
        }

        # ADR-0090 decision 13: a should rule's analyzer findings stay warnings under TreatWarningsAsErrors and CI's
        # -warnaserror, unless a must rule also lists the ID, since the owner's rules rank above outside authorities.
        Context 'should rules'' diagnostics in Directory.Build.props' {
            BeforeAll {
                $opener = "  <!-- should rules' diagnostics, generated by Build-AgentRules.ps1 from docs/standards (ADR-0090): don't edit -->"
                $close = "  <!-- end should rules' diagnostics -->"

                function New-DiagnosticsRepo {
                    param([string] $Props)
                    $root = New-Repo
                    $naming = New-Rule -Id 'STY-007' -Statement 'Naming.' -Strength 'should'
                    $naming['diagnostics'] = @('IDE1006', 'IDE0063', 'CS8602')
                    $kit = New-Rule -Id 'STY-014' -Statement 'Departures.'
                    $kit['diagnostics'] = @('IDE1006')
                    $regex = New-Rule -Id 'CS-023' -Statement 'Regex.' -Strength 'should'
                    $regex['diagnostics'] = @('SYSLIB1045', 'IDE0063')
                    New-StandardsFile -Topic 'code-style' -Title 'Code style' -Rules @($naming, $kit, $regex)
                    if ($null -ne $Props) { Set-Content -LiteralPath (Join-Path $root 'Directory.Build.props') -Value $Props -NoNewline }
                    $root
                }
            }

            It 'fills the block with the IDs only should rules list, sorted, and leaves the rest of the file alone' {
                $root = New-DiagnosticsRepo -Props "<Project>`n  <!-- before -->`n$opener`n  stale`n$close`n  <!-- after -->`n</Project>`n"

                Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

                $text = (Get-Content -Raw -LiteralPath (Join-Path $root 'Directory.Build.props')) -replace "`r`n", "`n"
                $text | Should -BeExactly ("<Project>`n  <!-- before -->`n$opener`n  <PropertyGroup>`n" +
                    "    <WarningsNotAsErrors>`$(WarningsNotAsErrors);CS8602;IDE0063;SYSLIB1045</WarningsNotAsErrors>`n" +
                    "    <MSBuildWarningsNotAsErrors>`$(MSBuildWarningsNotAsErrors);CS8602;IDE0063;SYSLIB1045</MSBuildWarningsNotAsErrors>`n" +
                    "  </PropertyGroup>`n$close`n  <!-- after -->`n</Project>`n")
            }

            It 'writes no property when no should rule lists a diagnostic of its own' {
                $root = New-Repo
                Set-Content -LiteralPath (Join-Path $root 'Directory.Build.props') -Value "<Project>`n$opener`n$close`n</Project>`n" -NoNewline

                Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

                $text = (Get-Content -Raw -LiteralPath (Join-Path $root 'Directory.Build.props')) -replace "`r`n", "`n"
                $text | Should -BeExactly "<Project>`n$opener`n  <!-- No should rule lists a diagnostic of its own. -->`n$close`n</Project>`n"
            }

            It '-Check finds a stale block' {
                $root = New-DiagnosticsRepo -Props "<Project>`n$opener`n$close`n</Project>`n"

                Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 1

                Should -Invoke Write-Host -ParameterFilter { "$Object" -match 'out of date: Directory\.Build\.props' }
            }

            It 'stops on an opener with no end line, and writes nothing' {
                $root = New-DiagnosticsRepo -Props "<Project>`n$opener`n</Project>`n"

                Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 1

                Should -Invoke Write-Host -ParameterFilter { "$Object" -match "Directory\.Build\.props.*end should rules' diagnostics" }
                Join-Path $root '.claude' 'rules' 'git.md' | Should -Not -Exist
            }
        }

        # An app keeps the kit's scripts in .kit/tools, so the file sits beside them there (ADR-0032).
        It 'writes the rule strengths to .kit/tools in an app' {
            $root = New-Repo
            New-Item -ItemType Directory -Path (Join-Path $root '.kit' 'tools') | Out-Null

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            Join-Path $root '.kit' 'tools' 'rule-strength.json' | Should -Exist
            Join-Path $root 'tools' 'rule-strength.json' | Should -Not -Exist
        }

        It 'writes the code-review instructions when docs/code-review.md exists, and none when it doesn''t' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $review = Join-Path $root '.github' 'instructions' 'code-review.instructions.md'
            $review | Should -Not -Exist

            Set-Content -Path (Join-Path $root 'docs' 'code-review.md') -Value "# Code review`n"
            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            $review | Should -Exist
        }

        It 'fills the rule blocks in AGENTS.md and the app template, and copies the filled AGENTS.md for Copilot' {
            $root = New-Repo
            $block = "<!-- rules from docs/standards/git.md: generated -->`n- GIT-001: an old copy.`n<!-- end rules -->"
            Set-Content -Path (Join-Path $root 'AGENTS.md') -Value "# Agent instructions`n`n## Git`n`n$block`n" -NoNewline
            New-Item -ItemType Directory -Path (Join-Path $root 'templates' 'app') | Out-Null
            Set-Content -Path (Join-Path $root 'templates' 'app' 'AGENTS.md') -Value "# {{Name}}`n`n$block`n" -NoNewline

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            Get-Content -Raw (Join-Path $root 'AGENTS.md') | Should -Match '(?m)^- GIT-001 \(must\): Merge\.$'
            Get-Content -Raw (Join-Path $root 'templates' 'app' 'AGENTS.md') | Should -Match '(?m)^- GIT-001 \(must\): Merge\.$'
            Get-Content -Raw (Join-Path $root '.github' 'copilot-instructions.md') | Should -Match '(?m)^- GIT-001 \(must\): Merge\.$'
            Get-Content -Raw (Join-Path $root 'AGENTS.md') | Should -Not -Match 'an old copy'
        }

        It 'with -Check, returns 1 and names AGENTS.md when a rule block is stale, without writing' {
            $root = New-Repo
            $agents = Join-Path $root 'AGENTS.md'
            Set-Content -Path $agents -Value "# Agent instructions`n`n<!-- rules from docs/standards/git.md: generated -->`n- GIT-001: Merge.`n<!-- end rules -->`n" -NoNewline
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $stale = (Get-Content -Raw $agents) -replace 'GIT-001 \(must\): Merge\.', 'GIT-001 (must): An edit by hand.'
            Set-Content -Path $agents -Value $stale -NoNewline

            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 1

            Should -Invoke Write-Host -ParameterFilter { "$Object" -match 'out of date: AGENTS\.md' }
            Get-Content -Raw $agents | Should -Match 'An edit by hand'
        }

        It 'fails before writing anything when a rule block names a standard that doesn''t exist' {
            $root = New-Repo
            Set-Content -Path (Join-Path $root 'AGENTS.md') -Value "<!-- rules from docs/standards/nope.md: generated -->`n<!-- end rules -->`n" -NoNewline

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 1

            Join-Path $root '.github' 'copilot-instructions.md' | Should -Not -Exist
            Join-Path $root '.claude' 'rules' 'git.md' | Should -Not -Exist
        }

        # Copilot's review of PR #68: skipping a missing AGENTS.md, as the app template may be skipped, wrote a
        # header-only copilot-instructions.md over the real one.
        It 'fails before writing anything when the root AGENTS.md is missing' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $copilot = Join-Path $root '.github' 'copilot-instructions.md'
            $before = Get-Content -Raw $copilot
            Remove-Item -Path (Join-Path $root 'AGENTS.md')

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 1

            Get-Content -Raw $copilot | Should -BeExactly $before
        }

        It 'with -Check, returns 0 when every generated file is current, even with CRLF line endings' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $rule = Join-Path $root '.claude' 'rules' 'git.md'
            Set-Content -Path $rule -Value ((Get-Content -Path $rule -Raw) -replace "`n", "`r`n") -NoNewline

            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 0
        }

        It 'with -Check, returns 1 and names a <Case> file, without writing anything' -ForEach @(
            @{ Case = 'hand-edited'; Change = { param($p) Add-Content -Path $p -Value '- GIT-999: Sneaked in.' } }
            @{ Case = 'missing'; Change = { param($p) Remove-Item -Path $p } }
        ) {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $rule = Join-Path $root '.claude' 'rules' 'git.md'
            & $Change $rule
            $before = if (Test-Path $rule) { Get-Content -Path $rule -Raw } else { $null }

            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 1

            Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*.claude/rules/git.md*' }
            $after = if (Test-Path $rule) { Get-Content -Path $rule -Raw } else { $null }
            $after | Should -Be $before
        }

        # The marker before ADR-0032 named tools/; files generated with either form are the generator's.
        It 'removes a stale generated file (<Form> marker) but keeps a hand-written one' -ForEach @(
            @{ Form = 'current'; Marker = '<!-- Generated by Build-AgentRules.ps1 from docs/standards/old-topic.md. Do not edit; edit the source and regenerate (AGENTS.md, Commands). -->' }
            @{ Form = 'pre-ADR-0032'; Marker = '<!-- Generated by tools/Build-AgentRules.ps1 from docs/standards/old-topic.md. Do not edit; edit the source and run ./tools/Build-AgentRules.ps1. -->' }
        ) {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $stale = Join-Path $root '.claude' 'rules' 'old-topic.md'
            $handWritten = Join-Path $root '.claude' 'rules' 'project-notes.md'
            Set-Content -Path $stale -Value $Marker
            Set-Content -Path $handWritten -Value '# Project notes'

            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 1
            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            $stale | Should -Not -Exist
            $handWritten | Should -Exist
            Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*removed: .claude/rules/old-topic.md*' }
        }

        It 'fails before writing or deleting anything when a standard has <Case>' -ForEach @(
            @{ Case = 'no front matter'; Text = "# Git`n`nThe delimiters were lost while editing.`n" }
            @{ Case = 'no rules key'; Text = "---`ntopic: git`n---`n`n# Git`n" }
        ) {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            Set-Content -Path (Join-Path $script:standards 'git.md') -Value $Text

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 1

            Join-Path $root '.claude' 'rules' 'git.md' | Should -Exist
            Join-Path $root '.github' 'instructions' 'git.instructions.md' | Should -Exist
            Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*docs/standards/git.md*' }
        }

        It 'keeps a hand-written file that quotes the generated marker in its text' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $notes = Join-Path $root '.claude' 'rules' 'project-notes.md'
            Set-Content -Path $notes -Value "---`npaths:`n  - 'src/**'`n---`n# Project notes`n`nGenerated files start with:`n`n    <!-- Generated by tools/Build-AgentRules.ps1 from docs/standards/git.md. -->`n"

            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 0
            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            $notes | Should -Exist
        }

        It 'removes a stale generated file that has path front matter' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $stale = Join-Path $root '.claude' 'rules' 'old-topic-old-001.md'
            Set-Content -Path $stale -Value "---`npaths:`n  - 'src/**'`n---`n<!-- Generated by tools/Build-AgentRules.ps1 from docs/standards/old-topic.md. Do not edit; edit the source and run ./tools/Build-AgentRules.ps1. -->`n"

            Invoke-AgentRuleBuild -RepoRoot $root | Should -Be 0

            $stale | Should -Not -Exist
        }

        It 'with -Check, returns 1 for an edit that only changes letter case, and a build repairs it' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $rule = Join-Path $root '.claude' 'rules' 'git.md'
            Set-Content -Path $rule -Value ((Get-Content -Path $rule -Raw) -creplace 'GIT-', 'git-') -NoNewline

            Invoke-AgentRuleBuild -RepoRoot $root -Check | Should -Be 1
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null

            Get-Content -Path $rule -Raw | Should -MatchExactly 'GIT-001'
        }

        It 'resolves a relative -RepoRoot against the PowerShell location, not the process directory' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            $processDirectory = [Environment]::CurrentDirectory
            try {
                # GetTempPath works on every OS; $env:TEMP is unset on Linux runners.
                [Environment]::CurrentDirectory = [System.IO.Path]::GetTempPath()
                Push-Location -Path (Split-Path -Path $root -Parent)

                Invoke-AgentRuleBuild -RepoRoot (Split-Path -Path $root -Leaf) -Check | Should -Be 0
                Invoke-AgentRuleBuild -RepoRoot (Split-Path -Path $root -Leaf) | Should -Be 0
            }
            finally {
                Pop-Location
                [Environment]::CurrentDirectory = $processDirectory
            }

            Join-Path $root '.claude' 'rules' 'git.md' | Should -Exist
        }

        It 'exits 1 when run as a script with -Check and a file has drifted' {
            $root = New-Repo
            Invoke-AgentRuleBuild -RepoRoot $root | Out-Null
            Add-Content -Path (Join-Path $root '.claude' 'rules' 'git.md') -Value 'drift'
            $script = Join-Path $PSScriptRoot '..' 'Build-AgentRules.ps1'

            $output = pwsh -NoProfile -File $script -RepoRoot $root -Check 2>&1 | Out-String

            $LASTEXITCODE | Should -Be 1 -Because $output
            $output | Should -Match 'git\.md'
        }
    }

    Context 'Copilot instructions' {
        It 'writes always-on rules with applyTo **' {
            New-StandardsFile -Topic 'git' -Title 'Git' -Rules @((New-Rule -Id 'GIT-001' -Statement 'Merge.'))

            $content = (Get-File '.github/instructions/git.instructions.md').Content

            $content | Should -Match "(?s)^---`napplyTo: '\*\*'`n---`n"
            $content | Should -Match '(?m)^- GIT-001 \(must\): Merge\.$'
        }

        It 'writes path-scoped rules with comma-separated applyTo globs' {
            New-StandardsFile -Topic 'code-style' -Title 'Code style' -Rules @(
                (New-Rule -Id 'STY-001' -Statement 'Baseline.' -Paths @('**/*.cs', '.editorconfig'))
            )

            (Get-File '.github/instructions/code-style-sty-001.instructions.md').Content | Should -Match "(?s)^---`napplyTo: '\*\*/\*\.cs,\.editorconfig'`n---`n"
        }
    }
}
