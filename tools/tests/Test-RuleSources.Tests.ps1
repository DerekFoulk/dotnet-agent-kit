#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }, @{ ModuleName = 'powershell-yaml'; ModuleVersion = '0.4.12' }

Describe 'Test-RuleSources.ps1' {
    BeforeAll {
        . (Join-Path $PSScriptRoot '..' 'Test-RuleSources.ps1')

        function New-Rule {
            param([hashtable] $Override = @{}, [string[]] $Remove = @())

            $rule = [ordered]@{
                id          = 'GIT-001'
                statement   = 'Pull requests merge into main with a merge commit.'
                why         = 'Keeps each red and green commit in history.'
                layer       = 'owner'
                basis       = 'preference'
                status      = 'accepted'
                strength    = 'should'
                sources     = @('owner, 2026-10-26', 'ADR-0007')
                enforcement = @(
                    [ordered]@{ kind = 'gate'; in = @('kit', 'app'); how = 'ruleset: merge-method rule (merge commit only)' }
                )
                scope       = 'core'
                paths       = @('**')
            }
            foreach ($key in $Override.Keys) { $rule[$key] = $Override[$key] }
            foreach ($key in $Remove) { $rule.Remove($key) }
            $rule
        }

        # A quote for each URL source, so a test about something else has a well-formed authority rule (ADR-0082).
        function New-QuotesFor {
            param([string[]] $Sources)
            , @(foreach ($source in $Sources) {
                    if ($source -match '^(https?://\S+), retrieved (\S+)$') {
                        [ordered]@{ source = $Matches[1]; retrieved = $Matches[2]; text = 'The page''s own words.' }
                    }
                })
        }

        function New-StandardsFile {
            param([string] $Name = 'git', [object[]] $Rules = @(New-Rule))

            $frontMatter = ConvertTo-Yaml ([ordered]@{ topic = $Name; rules = $Rules })
            Set-Content -Path (Join-Path $script:standards "$Name.md") -Value "---`n$frontMatter---`n`n# $Name`n"
        }

        function Get-Problem {
            @(Get-RuleSourceProblem -StandardsPath $script:standards -AdrPath $script:adr)
        }
    }

    BeforeEach {
        $script:standards = Join-Path $TestDrive "standards-$(New-Guid)"
        $script:adr = Join-Path $TestDrive "adr-$(New-Guid)"
        New-Item -ItemType Directory -Path $script:standards, $script:adr | Out-Null
        Set-Content -Path (Join-Path $script:adr '0007-github-flow.md') -Value '# ADR-0007'
        # ADR-0084: the app types a rule's scope can name, kept beside the standards.
        Set-Content -Path (Join-Path $script:standards 'app-types.yml') -Value @'
types:
  - id: web-api
    name: ASP.NET Core Web API
    docs: https://learn.microsoft.com/aspnet/core/web-api/
  - id: maui
    name: .NET MAUI
    docs: https://learn.microsoft.com/dotnet/maui/
'@
        # ADR-0090: the conditions a rule's when can name, kept beside the standards.
        Set-Content -Path (Join-Path $script:standards 'conditions.yml') -Value @'
conditions:
  - id: has-sign-in
    meaning: The app signs users in.
    intake: { card: signIn, yes: [entra-id], no: [none] }
  - id: holds-personal-data
    meaning: The app holds personal data.
    recordedBy: Not asked by the intake yet.
'@
    }

    Context 'structure' {
        It 'finds no problems in a complete rule' {
            New-StandardsFile

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports a rule missing <Field>' -ForEach @(
            @{ Field = 'id' }, @{ Field = 'statement' }, @{ Field = 'layer' }, @{ Field = 'basis' },
            @{ Field = 'status' }, @{ Field = 'sources' }, @{ Field = 'enforcement' }
        ) {
            New-StandardsFile -Rules @(New-Rule -Remove $Field)

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*$Field*"
            $problems[0].File | Should -Be 'git.md'
        }

        It 'reports an empty sources list' {
            New-StandardsFile -Rules @(New-Rule -Override @{ sources = @() })

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*sources*'
        }

        It 'reports a standards file with no front matter' {
            Set-Content -Path (Join-Path $script:standards 'loose.md') -Value '# No front matter'

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*front matter*'
        }

        It 'reports a standards file whose front matter has no rules' {
            Set-Content -Path (Join-Path $script:standards 'empty.md') -Value "---`ntopic: empty`n---`n"

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*no rules*'
        }
    }

    Context 'sources' {
        It 'accepts the source <Source>' -ForEach @(
            @{ Source = 'owner, 2026-10-26'; Basis = 'preference' }
            @{ Source = 'ADR-0007'; Basis = 'preference' }
            @{ Source = 'https://learn.microsoft.com/dotnet/fundamentals/code-analysis/overview, retrieved 2026-11-01'; Basis = 'authority' }
        ) {
            $layer = if ($Basis -eq 'authority') { 'outside' } else { 'owner' }
            New-StandardsFile -Rules @(New-Rule -Override @{
                    sources = @($Source); basis = $Basis; layer = $layer; status = 'accepted'; quotes = New-QuotesFor $Source
                })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports the source <Source> (<Reason>)' -ForEach @(
            @{ Source = 'https://learn.microsoft.com/dotnet/fundamentals/code-analysis/overview'; Reason = 'outside source with no retrieval date'; Expected = '*retrieved*' }
            @{ Source = 'https://example.com/x, retrieved last week'; Reason = 'retrieval date not a date'; Expected = '*retrieved*' }
            @{ Source = 'https:///missing-host, retrieved 2026-11-01'; Reason = 'URL with no host'; Expected = '*not a valid http(s) URL*' }
            @{ Source = 'https://exa`mple.com/x, retrieved 2026-11-01'; Reason = 'URL with an invalid host'; Expected = '*not a valid http(s) URL*' }
            @{ Source = 'owner'; Reason = 'owner with no date'; Expected = '*owner, YYYY-MM-DD*' }
            @{ Source = 'owner, 2026-13-45'; Reason = 'owner with an impossible date'; Expected = '*owner, YYYY-MM-DD*' }
            @{ Source = 'ADR-0099'; Reason = 'ADR that does not exist'; Expected = '*ADR-0099*not found*' }
            @{ Source = 'a blog I read'; Reason = 'unrecognized form'; Expected = '*not a recognized source*' }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ sources = @($Source) })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].RuleId | Should -Be 'GIT-001'
            $problems[0].Message | Should -BeLike $Expected
        }
    }

    Context 'values' {
        It 'accepts layer <Layer> and status <Status>' -ForEach @(
            @{ Layer = 'owner'; Status = 'accepted'; Basis = 'preference' }
            @{ Layer = 'outside'; Status = 'retired'; Basis = 'authority' }
        ) {
            # A retired rule isn't in force, so it needs no quote; an outside rule is an authority's.
            $sources = if ($Basis -eq 'authority') { @('https://example.com/guide, retrieved 2026-11-01') } else { @('owner, 2026-10-26') }
            New-StandardsFile -Rules @(New-Rule -Override @{ layer = $Layer; status = $Status; basis = $Basis; sources = $sources })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports <Field> <Value>' -ForEach @(
            @{ Field = 'layer'; Value = 'team' }
            @{ Field = 'basis'; Value = 'taste' }
            @{ Field = 'status'; Value = 'draft' }
            @{ Field = 'status'; Value = 'proposed' }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ $Field = $Value })

            (Get-Problem | ForEach-Object Message) | Should -BeLike "*$Field*$Value*"
        }
    }

    # ADR-0090: a strength says how strongly a rule applies, from its source's words: must, should or consider.
    Context 'strength' {
        It 'accepts strength <Strength>' -ForEach @(
            @{ Strength = 'should' }
            @{ Strength = 'consider' }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = $Strength; enforcement = @([ordered]@{ kind = 'advisory'; in = @('kit'); how = 'code review' }) })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports a rule in force with no strength' {
            New-StandardsFile -Rules @(New-Rule -Remove 'strength')

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*missing 'strength'*must, should or consider*ADR-0090*"
        }

        It 'reports strength <Strength>' -ForEach @(
            @{ Strength = 'may' }
            @{ Strength = 'MUST' }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = $Strength })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*strength '$Strength'*must, should, consider*"
        }

        # An agent can't make a source sound stricter than it is: an authority must needs a must-word in a quote.
        It 'accepts an authority must whose quote says <Text>' -ForEach @(
            @{ Text = 'Apps must validate tokens.' }
            @{ Text = 'DO name it in PascalCase.' }
            @{ Text = 'DO NOT expose it.' }
            @{ Text = 'Do not store secrets in code.' }
            @{ Text = 'Don''t block on async code.' }
            @{ Text = 'Never grant execute permission.' }
            @{ Text = 'Verify that the application uses TLS.' }
            @{ Text = 'Always dispose the call.' }
            @{ Text = 'A key is required for this call.' }
        ) {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; strength = 'must'; ratified = 'ADR-0007'; sources = @($url)
                    quotes = @([ordered]@{ source = 'https://example.com/guide'; retrieved = '2026-11-01'; text = $Text })
                })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports an authority must whose quotes say only <Text>' -ForEach @(
            @{ Text = 'You should validate tokens.' }
            @{ Text = 'Consider a fallback policy; you can opt out.' }
            @{ Text = 'Do this when it fits.' }
        ) {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; strength = 'must'; ratified = 'ADR-0007'; sources = @($url)
                    quotes = @([ordered]@{ source = 'https://example.com/guide'; retrieved = '2026-11-01'; text = $Text })
                })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*strength 'must'*no quote*must-word*should*ADR-0090*"
        }

        # A consider rule is advice: no gate runs on it, so a gate part on one would fail a change for advice.
        It 'reports a consider rule with a gate' {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = 'consider' })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*strength 'consider'*gate*advisory*should*ADR-0090*"
        }

        It 'reports status proposed, saying strength replaced it' {
            New-StandardsFile -Rules @(New-Rule -Override @{ status = 'proposed' })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*status 'proposed'*strength*accepted*ADR-0090*"
        }

        It 'needs no strength on a retired rule' {
            New-StandardsFile -Rules @(New-Rule -Override @{ status = 'retired' } -Remove 'strength')

            Get-Problem | Should -BeNullOrEmpty
        }
    }

    # ADR-0063: basis says where a rule's substance comes from. An authority's rule cites the authority by URL;
    # the owner's preference cites him or the ADR he accepted.
    Context 'basis' {
        It 'accepts an authority rule that cites a URL' {
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; status = 'accepted'
                    sources = @('https://learn.microsoft.com/dotnet/fundamentals/code-analysis/overview, retrieved 2026-11-01')
                    quotes = New-QuotesFor 'https://learn.microsoft.com/dotnet/fundamentals/code-analysis/overview, retrieved 2026-11-01'
                })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'accepts an authority rule that cites an http URL' {
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; status = 'accepted'; sources = @('http://example.com/guide, retrieved 2026-11-01')
                    quotes = New-QuotesFor 'http://example.com/guide, retrieved 2026-11-01'
                })

            Get-Problem | Should -BeNullOrEmpty
        }

        # ADR-0082: an authority rule says only what its pages say, so it cites pages only. An owner's decision or an
        # ADR in its sources would mean part of it is the kit's: that part is a preference rule of its own.
        It 'reports an authority rule that also cites <Source>' -ForEach @(
            @{ Source = 'owner, 2026-10-26' }
            @{ Source = 'ADR-0007' }
        ) {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; status = 'accepted'; sources = @($url, $Source); quotes = New-QuotesFor $url
                })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*authority*cites pages only*$Source*preference*ratified*"
        }

        It 'reports basis <Basis> with layer <Layer>' -ForEach @(
            @{ Basis = 'authority'; Layer = 'owner' }
            @{ Basis = 'preference'; Layer = 'outside' }
        ) {
            $sources = if ($Basis -eq 'authority') { @('https://example.com/guide, retrieved 2026-11-01') } else { @('owner, 2026-10-26') }
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = $Basis; layer = $Layer; status = 'accepted'; sources = $sources; quotes = New-QuotesFor $sources
                })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*basis '$Basis'*layer '$Layer'*"
        }

        # ADR-0090 decision 16 (the owner, 2026-11-29): no floor layer; a developer's preferences rank above everything.
        It 'reports layer floor with basis <Basis>' -ForEach @(
            @{ Basis = 'authority' }
            @{ Basis = 'preference' }
        ) {
            $sources = if ($Basis -eq 'authority') { @('https://example.com/guide, retrieved 2026-11-01') } else { @('owner, 2026-10-26') }
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = $Basis; layer = 'floor'; status = 'accepted'; sources = $sources; quotes = New-QuotesFor $sources
                })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*layer 'floor'*owner, outside*no floor layer*ADR-0090*"
        }

        # The owner's acceptance of an authority rule is recorded, not mixed into its sources.
        It 'accepts an accepted authority rule ratified by <Ratified>' -ForEach @(
            @{ Ratified = 'owner, 2026-11-12' }
            @{ Ratified = 'ADR-0007' }
        ) {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; status = 'accepted'; ratified = $Ratified; sources = @($url); quotes = New-QuotesFor $url
                })

            Get-Problem | Should -BeNullOrEmpty
        }

        # ADR-0090: an authority rule is in force once its quotes are on its pages; ratified, where present, is history.
        It 'accepts an accepted authority rule with no ratified' {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            New-StandardsFile -Rules @(New-Rule -Override @{ basis = 'authority'; layer = 'outside'; status = 'accepted'; sources = @($url); quotes = New-QuotesFor $url })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports an accepted authority rule with ratified <Case>' -ForEach @(
            @{ Case = 'not an owner date or an ADR'; Ratified = 'the owner'; Expected = "*ratified 'the owner'*owner, YYYY-MM-DD*ADR*" }
            @{ Case = 'an owner with no real date'; Ratified = 'owner, 2026-13-45'; Expected = "*ratified*owner, YYYY-MM-DD*" }
            @{ Case = 'an ADR that doesn''t exist'; Ratified = 'ADR-9999'; Expected = "*ratified*ADR-9999*not found*" }
        ) {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            $rule = New-Rule -Override @{ basis = 'authority'; layer = 'outside'; status = 'accepted'; sources = @($url); quotes = New-QuotesFor $url }
            if ($Ratified) { $rule['ratified'] = $Ratified }
            New-StandardsFile -Rules @($rule)

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }

        # ADR-0090: the kit's own rules start at should, and only the owner moves one to must, recorded in ratified.
        It 'accepts a kit must ratified by <Ratified>' -ForEach @(
            @{ Ratified = 'owner, 2026-11-25' }
            @{ Ratified = 'ADR-0007' }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = 'must'; ratified = $Ratified })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports a kit must with no ratified' {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = 'must' })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*kit rule*must*ratified*owner*origin*"
        }

        # ADR-0090 decision 17: the 93 carried-over rules' origins are traced, so the marker for an untraced one is gone.
        It 'reports a rule in force still ratified by ADR-0090, the marker for an untraced origin' {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = 'must'; ratified = 'ADR-0090' })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*ratified: ADR-0090*origin*decision 17*"
        }

        It 'reports a kit must ratified by <Ratified>' -ForEach @(
            @{ Ratified = 'the owner' }
            @{ Ratified = 'ADR-9999' }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = 'must'; ratified = $Ratified })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*ratified*$Ratified*"
        }

        # ADR-0090 decision 17 (the owner, 2026-11-29): a kit default says where each part came from, the owner's own words
        # or an agent's text he explicitly adopted in his own words, so origin stands in for ratified.
        It 'accepts a kit must whose origin is <Case>, with no ratified' -ForEach @(
            @{ Case = 'the owner''s words'; Part = [ordered]@{ part = 'Merge commits'; by = 'owner'; words = 'I have always used GitFlow with no fast-forward merges.'; said = '2026-10-26, StarCitizenCcuTool session 7d44c7a2' } }
            @{ Case = 'an agent part he adopted in his words'; Part = [ordered]@{ part = 'Merge commits'; by = 'agent'; approved = '2026-11-10, kit session 1234'; words = 'Sounds good. Do so.' } }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ strength = 'must'; origin = @($Part) })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports an origin <Case>' -ForEach @(
            @{ Case = 'that isn''t a list'; Origin = 'the owner'; Expected = '*origin must be a list of parts*' }
            @{ Case = 'part with no part'; Origin = @([ordered]@{ by = 'owner'; words = 'Merge.'; said = '2026-10-26, here' }); Expected = "*origin part*no 'part'*" }
            @{ Case = 'part by someone else'; Origin = @([ordered]@{ part = 'p'; by = 'team'; words = 'Merge.'; said = '2026-10-26, here' }); Expected = "*origin part*by 'team'*owner or agent*" }
            @{ Case = 'owner part with no words'; Origin = @([ordered]@{ part = 'p'; by = 'owner'; said = '2026-10-26, here' }); Expected = "*owner part*words*" }
            @{ Case = 'owner part with no said'; Origin = @([ordered]@{ part = 'p'; by = 'owner'; words = 'Merge.' }); Expected = "*owner part*said*YYYY-MM-DD, where*" }
            @{ Case = 'owner part said with no date'; Origin = @([ordered]@{ part = 'p'; by = 'owner'; words = 'Merge.'; said = 'in a chat' }); Expected = "*said 'in a chat'*YYYY-MM-DD, where*" }
            @{ Case = 'owner part said on a day its sources don''t name'; Origin = @([ordered]@{ part = 'p'; by = 'owner'; words = 'Merge.'; said = '2026-11-02, here' }); Expected = "*said 2026-11-02*owner, 2026-11-02*sources*" }
            @{ Case = 'agent part with no approved'; Origin = @([ordered]@{ part = 'p'; by = 'agent' }); Expected = "*agent part*approved*" }
            @{ Case = 'agent part approved with no date'; Origin = @([ordered]@{ part = 'p'; by = 'agent'; approved = 'PR 88' }); Expected = "*approved 'PR 88'*YYYY-MM-DD, where*" }
            # The owner, 2026-11-29: approving or merging a pull request, or a blanket answer, isn't adopting a rule.
            @{ Case = 'agent part approved only by a pull request'; Origin = @([ordered]@{ part = 'p'; by = 'agent'; approved = '2026-11-15, PR 88' }); Expected = "*agent part*no 'words'*adopting*pull request*" }
            @{ Case = 'agent part approved after the policy with no words'; Origin = @([ordered]@{ part = 'p'; by = 'agent'; approved = '2026-12-02, PR 200' }); Expected = "*agent part*no 'words'*adopting*pull request*" }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ origin = $Origin })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }

        It 'reports an authority rule that cites no URL' {
            New-StandardsFile -Rules @(New-Rule -Override @{ basis = 'authority'; sources = @('owner, 2026-10-26', 'ADR-0007') })

            # It has no quote either, since it cites no page to quote; that's reported too.
            (Get-Problem | ForEach-Object Message) -join "`n" | Should -BeLike '*authority*URL*'
        }

        It 'reports a preference that cites neither the owner nor an ADR' {
            New-StandardsFile -Rules @(New-Rule -Override @{
                    sources = @('https://learn.microsoft.com/dotnet/fundamentals/code-analysis/overview, retrieved 2026-11-01')
                })

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*preference*owner*ADR*'
        }
    }

    # ADR-0082: an authority rule stores the sentence on each cited page that says what the rule says, so a reader
    # and the reviewer can compare the two; a rule worded beyond its quote is the kit's, and says so (preference).
    Context 'quotes' {
        BeforeAll {
            function New-Quote {
                param([hashtable] $Override = @{}, [string[]] $Remove = @())
                $quote = [ordered]@{
                    source    = 'https://learn.microsoft.com/ef/core/testing/'
                    retrieved = '2026-11-17'
                    text      = 'We recommend testing against the same database system you use in production.'
                }
                foreach ($key in $Override.Keys) { $quote[$key] = $Override[$key] }
                foreach ($key in $Remove) { $quote.Remove($key) }
                $quote
            }
            function New-AuthorityRule {
                param([hashtable] $Override = @{}, [string[]] $Remove = @())
                $rule = New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; status = 'accepted'
                    sources = @('https://learn.microsoft.com/ef/core/testing/, retrieved 2026-11-17'); quotes = @(New-Quote)
                }
                foreach ($key in $Override.Keys) { $rule[$key] = $Override[$key] }
                foreach ($key in $Remove) { $rule.Remove($key) }
                $rule
            }
        }

        It 'accepts an authority rule whose cited page has a quote' {
            New-StandardsFile -Rules @(New-AuthorityRule)

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports an authority rule with quotes <Case>' -ForEach @(
            @{ Case = 'missing'; Value = $null }
            @{ Case = 'empty'; Value = @() }
        ) {
            $rule = if ($null -eq $Value) { New-AuthorityRule -Remove 'quotes' } else { New-AuthorityRule -Override @{ quotes = $Value } }
            New-StandardsFile -Rules @($rule)

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].RuleId | Should -Be 'GIT-001'
            $problems[0].Message | Should -BeLike "*authority*quote*"
        }

        It 'reports a quote whose <Field> is <Case>' -ForEach @(
            @{ Field = 'source'; Case = 'missing'; Value = $null; Expected = "*quote*source*" }
            @{ Field = 'retrieved'; Case = 'missing'; Value = $null; Expected = "*quote*retrieved*" }
            @{ Field = 'text'; Case = 'missing'; Value = $null; Expected = "*quote*text*" }
            @{ Field = 'text'; Case = 'blank'; Value = '   '; Expected = "*quote*text*" }
            @{ Field = 'retrieved'; Case = 'not a date'; Value = 'last week'; Expected = "*quote*retrieved*YYYY-MM-DD*" }
        ) {
            $quote = if ($null -eq $Value) { New-Quote -Remove $Field } else { New-Quote -Override @{ $Field = $Value } }
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{ quotes = @($quote) })

            # A quote with no source also leaves the cited page unquoted, which is reported as well.
            (Get-Problem | ForEach-Object Message) -join "`n" | Should -BeLike $Expected
        }

        It 'reports a quote written as a string, not a map' {
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{ quotes = @('We recommend testing against production.') })

            (Get-Problem | ForEach-Object Message) -join "`n" | Should -BeLike '*quote*source, retrieved and text*'
        }

        It 'reports a quote whose page the rule doesn''t cite' {
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{
                    quotes = @((New-Quote), (New-Quote -Override @{ source = 'https://learn.microsoft.com/ef/core/other' }))
                })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*quote*https://learn.microsoft.com/ef/core/other*not one of the rule's sources*"
        }

        It 'reports a quote read on another day than its source says' {
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{ quotes = @(New-Quote -Override @{ retrieved = '2026-11-16' }) })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*quote*2026-11-16*source*2026-11-17*"
        }

        It 'reports an authority rule that cites a page it doesn''t quote' {
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{
                    sources = @('https://learn.microsoft.com/ef/core/testing/, retrieved 2026-11-17', 'https://learn.microsoft.com/ef/core/other, retrieved 2026-11-17')
                })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*https://learn.microsoft.com/ef/core/other*no quote*"
        }

        It 'reports a quote that skips words with <Mark>' -ForEach @(
            @{ Mark = '...' }
            @{ Mark = '…' }
        ) {
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{ quotes = @(New-Quote -Override @{ text = "We recommend testing $Mark in production." }) })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike '*quote*ellipsis*one contiguous passage*'
        }

        It 'accepts dots that are part of the page''s code: <Text>' -ForEach @(
            @{ Text = "Don't use _ = Task.Run(...) to discard a task." }
            @{ Text = 'Prefer ForAll(...) to Parallel.ForEach(source, ...).' }
        ) {
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{ quotes = @(New-Quote -Override @{ text = $Text }) })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports a quote that skips words with <Mark> (<Case>)' -ForEach @(
            @{ Case = 'at the start'; Mark = '...'; Text = '... testing in production.' }
            @{ Case = 'in brackets'; Mark = '[...]'; Text = 'We recommend [...] testing in production.' }
        ) {
            New-StandardsFile -Rules @(New-AuthorityRule -Override @{ quotes = @(New-Quote -Override @{ text = $Text }) })

            (Get-Problem | ForEach-Object Message) -join "`n" | Should -BeLike '*quote*ellipsis*'
        }

        It 'accepts a preference rule that also stores a quote' {
            New-StandardsFile -Rules @(New-Rule -Override @{
                    sources = @('owner, 2026-10-26', 'https://learn.microsoft.com/ef/core/testing/, retrieved 2026-11-17'); quotes = @(New-Quote)
                })

            Get-Problem | Should -BeNullOrEmpty
        }
    }

    # ADR-0084: every rule names its scope, so an app gets only the rules that fit it: core, for every app type, or the
    # supported app types in app-types.yml it applies to.
    Context 'scope' {
        It 'accepts a rule for <Case>' -ForEach @(
            @{ Case = 'every app type'; Scope = 'core' }
            @{ Case = 'one app type'; Scope = @('maui') }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ scope = $Scope })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports scope <Case>' -ForEach @(
            @{ Case = 'missing'; Scope = $null; Expected = "*scope*" }
            @{ Case = 'empty'; Scope = @(); Expected = "*scope*" }
            @{ Case = 'a word other than core'; Scope = 'all'; Expected = "*scope 'all'*core*" }
            @{ Case = 'naming an unknown app type'; Scope = @('wpf'); Expected = "*app type 'wpf'*app-types.yml*" }
            @{ Case = 'naming core in a list'; Scope = @('core', 'maui'); Expected = "*core*alone*" }
            @{ Case = 'listing every app type'; Scope = @('web-api', 'maui'); Expected = "*every app type*core*" }
        ) {
            $rule = if ($null -eq $Scope) { New-Rule -Remove 'scope' } else { New-Rule -Override @{ scope = $Scope } }
            New-StandardsFile -Rules @($rule)

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }

        It 'reports the field projectTypes, which scope replaced' {
            New-StandardsFile -Rules @(New-Rule -Override @{ projectTypes = @('maui') })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*projectTypes*scope*"
        }

        It 'needs no scope on a retired rule' {
            New-StandardsFile -Rules @(New-Rule -Override @{ status = 'retired' } -Remove 'scope')

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports an app types file that <Case>' -ForEach @(
            @{ Case = 'is missing'; Yaml = $null; Expected = '*app-types.yml*missing*' }
            @{ Case = 'repeats an id'; Yaml = "types:`n  - { id: maui, name: A, docs: 'https://learn.microsoft.com/a' }`n  - { id: maui, name: B, docs: 'https://learn.microsoft.com/b' }"; Expected = "*app-types.yml*'maui'*more than once*" }
            @{ Case = 'has a type with no name'; Yaml = "types:`n  - { id: maui, docs: 'https://learn.microsoft.com/a' }"; Expected = "*app-types.yml*'maui'*name*" }
            @{ Case = 'has a type with no docs URL'; Yaml = "types:`n  - { id: maui, name: A, docs: 'see the docs' }"; Expected = "*app-types.yml*'maui'*docs*URL*" }
            @{ Case = 'names a type core'; Yaml = "types:`n  - { id: core, name: A, docs: 'https://learn.microsoft.com/a' }"; Expected = "*app-types.yml*'core'*reserved*" }
        ) {
            $path = Join-Path $script:standards 'app-types.yml'
            if ($null -eq $Yaml) { Remove-Item -LiteralPath $path } else { Set-Content -LiteralPath $path -Value $Yaml }
            New-StandardsFile

            (Get-Problem | ForEach-Object Message) -join "`n" | Should -BeLike $Expected
        }
    }

    # ADR-0090: a rule that holds only for some apps says so in when, a list of the conditions in conditions.yml.
    Context 'when' {
        It 'accepts a rule whose when names <Case>' -ForEach @(
            @{ Case = 'one condition'; When = @('has-sign-in') }
            @{ Case = 'two conditions'; When = @('has-sign-in', 'holds-personal-data') }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ when = $When })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports when <Case>' -ForEach @(
            @{ Case = 'written as one string'; When = 'has-sign-in'; Expected = "*when*list*" }
            @{ Case = 'empty'; When = @(); Expected = "*when*empty*leave it out*" }
            @{ Case = 'naming an unknown condition'; When = @('has-cats'); Expected = "*condition 'has-cats'*conditions.yml*has-sign-in*" }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ when = $When })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }

        # Decision 8: a rule carries its source's conditions. A quote that limits itself to some apps needs a when, or a
        # reason the phrase isn't a condition on which apps the rule holds for (a code condition, a description).
        It 'reports an authority rule whose quote says <Text>, with no when' -ForEach @(
            @{ Text = 'For a server-side app where most endpoints require authentication, set a fallback policy.' }
            @{ Text = 'If your app requires cookies, avoid IHttpClientFactory.' }
            @{ Text = 'Applications that connect to your database should expect transient errors.' }
        ) {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; sources = @($url)
                    quotes = @([ordered]@{ source = 'https://example.com/guide'; retrieved = '2026-11-01'; text = $Text })
                })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*quote*condition about the app*when*unconditional*ADR-0090*"
        }

        It 'accepts an authority rule whose quote names a condition, with <Case>' -ForEach @(
            @{ Case = 'a when'; Field = 'when'; Value = @('has-sign-in') }
            @{ Case = 'a reason it holds for every app'; Field = 'unconditional'; Value = '"the app" is described, not a condition' }
        ) {
            $url = 'https://example.com/guide, retrieved 2026-11-01'
            New-StandardsFile -Rules @(New-Rule -Override @{
                    basis = 'authority'; layer = 'outside'; sources = @($url); $Field = $Value
                    quotes = @([ordered]@{ source = 'https://example.com/guide'; retrieved = '2026-11-01'; text = 'If your app requires cookies, avoid IHttpClientFactory.' })
                })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports unconditional on a rule that also has a when' {
            New-StandardsFile -Rules @(New-Rule -Override @{ when = @('has-sign-in'); unconditional = 'no condition' })

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*unconditional*when*both*'
        }

        It 'reports a conditions file that <Case>' -ForEach @(
            @{ Case = 'is missing'; Yaml = $null; Expected = '*conditions.yml*missing*' }
            @{ Case = 'lists no conditions'; Yaml = 'conditions: []'; Expected = '*conditions.yml*no conditions*' }
            @{ Case = 'has an id not in lower-case-with-dashes'; Yaml = "conditions:`n  - { id: HasSignIn, meaning: A, recordedBy: B }"; Expected = "*conditions.yml*HasSignIn*lower-case*" }
            @{ Case = 'repeats an id'; Yaml = "conditions:`n  - { id: a, meaning: A, recordedBy: B }`n  - { id: a, meaning: A, recordedBy: B }"; Expected = "*conditions.yml*'a'*more than once*" }
            @{ Case = 'has a condition with no meaning'; Yaml = "conditions:`n  - { id: a, recordedBy: B }"; Expected = "*conditions.yml*'a'*meaning*" }
            @{ Case = 'says neither how the intake records a condition nor where else'; Yaml = "conditions:`n  - { id: a, meaning: A }"; Expected = "*conditions.yml*'a'*intake*recordedBy*" }
            @{ Case = 'says both'; Yaml = "conditions:`n  - { id: a, meaning: A, recordedBy: B, intake: { card: signIn, yes: [x], no: [none] } }"; Expected = "*conditions.yml*'a'*intake*recordedBy*" }
            @{ Case = 'has an intake with no card'; Yaml = "conditions:`n  - { id: a, meaning: A, intake: { yes: [x], no: [none] } }"; Expected = "*conditions.yml*'a'*card*" }
            @{ Case = 'has an intake option both yes and no'; Yaml = "conditions:`n  - { id: a, meaning: A, intake: { card: signIn, yes: [x], no: [x] } }"; Expected = "*conditions.yml*'a'*'x'*yes and no*" }
        ) {
            $path = Join-Path $script:standards 'conditions.yml'
            if ($null -eq $Yaml) { Remove-Item -LiteralPath $path } else { Set-Content -LiteralPath $path -Value $Yaml }
            New-StandardsFile

            (Get-Problem | ForEach-Object Message) -join "`n" | Should -BeLike $Expected
        }
    }

    # ADR-0090 decision 13: diagnostics lists the analyzer and compiler IDs whose findings are the rule's own, which
    # Build-AgentRules keeps as warnings for a should rule; so a rule that lists any has a build gate to report them.
    Context 'diagnostics' {
        BeforeAll {
            $buildGate = @([ordered]@{ kind = 'gate'; in = @('kit', 'app'); how = 'build: IDE0063 at warning' })
        }

        It 'accepts a rule with a build gate that lists <Case>' -ForEach @(
            @{ Case = 'an analyzer ID'; Diagnostics = @('IDE0063') }
            @{ Case = 'compiler and analyzer IDs'; Diagnostics = @('CS8602', 'CA1051', 'SYSLIB1045') }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ diagnostics = $Diagnostics; enforcement = $buildGate })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports diagnostics <Case>' -ForEach @(
            @{ Case = 'written as one string'; Diagnostics = 'IDE0063'; Expected = '*diagnostics*list*' }
            @{ Case = 'that are empty'; Diagnostics = @(); Expected = '*diagnostics*empty*leave it out*' }
            @{ Case = 'with an ID that names no diagnostic'; Diagnostics = @('ide0063'); Expected = "*diagnostic 'ide0063'*CA1051*" }
            @{ Case = 'with an ID twice'; Diagnostics = @('IDE0063', 'IDE0063'); Expected = "*diagnostic 'IDE0063'*more than once*" }
        ) {
            New-StandardsFile -Rules @(New-Rule -Override @{ diagnostics = $Diagnostics; enforcement = $buildGate })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }

        It 'reports diagnostics on a rule with no build gate to report them' {
            New-StandardsFile -Rules @(New-Rule -Override @{ diagnostics = @('IDE0063') })

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*diagnostics*no build gate*ADR-0090*'
        }
    }

    # ADR-0063: enforcement is a list of parts, each a gate (a tool fails the change) or advisory (a person or the
    # reviewer agent checks it), in the kit, in apps or both.
    Context 'enforcement parts' {
        It 'accepts a gate and an advisory part with a reason' {
            New-StandardsFile -Rules @(New-Rule -Override @{
                    enforcement = @(
                        [ordered]@{ kind = 'gate'; in = @('kit'); how = 'ci: the sample''s tests' }
                        [ordered]@{ kind = 'advisory'; in = @('app'); how = 'until the app copies the sample''s tests' }
                    )
                })

            Get-Problem | Should -BeNullOrEmpty
        }

        It 'reports enforcement written as one string' {
            New-StandardsFile -Rules @(New-Rule -Override @{ enforcement = 'ci: a check' })

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*enforcement*list of parts*'
        }

        # Review 1 of PR 1: a single part not in a list, and a list of strings, were the likeliest mistakes.
        It 'reports enforcement written as one part, not a list' {
            New-StandardsFile -Rules @(New-Rule -Override @{ enforcement = [ordered]@{ kind = 'gate'; in = @('kit'); how = 'ci: a check' } })

            (Get-Problem | ForEach-Object Message) | Should -BeLike '*enforcement*list of parts*'
        }

        It 'reports a part written as a string' {
            New-StandardsFile -Rules @(New-Rule -Override @{ enforcement = @('ci: a check') })

            (Get-Problem | ForEach-Object Message) | Should -BeLike "*part 'ci: a check'*kind, in and how*"
        }

        It 'reports in written as <In> (<Reason>)' -ForEach @(
            @{ In = 'kit'; Reason = 'a word, not a list'; Expected = "*in*list*" }
            @{ In = $null; Reason = 'no in key'; Expected = "*part*no 'in'*" }
            @{ In = @('kit', 'cloud'); Reason = 'one known place, one not'; Expected = "*in 'cloud'*kit, app*" }
            @{ In = @(''); Reason = 'a list holding only an empty value'; Expected = "*part*no 'in'*" }
        ) {
            $part = [ordered]@{ kind = 'gate'; in = $In; how = 'ci: a check' }
            if ($null -eq $In) { $part.Remove('in') }
            New-StandardsFile -Rules @(New-Rule -Override @{ enforcement = @($part) })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }

        It 'reports a part whose <Field> is <Value>' -ForEach @(
            @{ Field = 'kind'; Value = 'maybe'; Expected = '*kind*maybe*gate, advisory*' }
            @{ Field = 'kind'; Value = $null; Expected = '*part*kind*' }
            @{ Field = 'in'; Value = @('cloud'); Expected = '*in*cloud*kit, app*' }
            @{ Field = 'in'; Value = @(); Expected = '*part*in*' }
            @{ Field = 'how'; Value = '  '; Expected = '*part*how*' }
        ) {
            $part = [ordered]@{ kind = 'gate'; in = @('kit'); how = 'ci: a check' }
            if ($null -eq $Value) { $part.Remove($Field) } else { $part[$Field] = $Value }
            New-StandardsFile -Rules @(New-Rule -Override @{ enforcement = @($part) })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].RuleId | Should -Be 'GIT-001'
            $problems[0].Message | Should -BeLike $Expected
        }

        It 'reports a rule id used twice, across files' {
            New-StandardsFile -Name 'git'
            New-StandardsFile -Name 'testing'

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].File | Should -Be 'testing.md'
            $problems[0].Message | Should -BeLike '*GIT-001*git.md*'
        }
    }

    # ADR-0103: an agent rule says how an AI agent behaves. It's the owner's, ranked with the kit defaults, and lives
    # in its own file, agent-rules.md, beside the topic files.
    Context 'agent rules' {
        BeforeAll {
            function New-AgentRule {
                param([hashtable] $Override = @{}, [string[]] $Remove = @())

                $words = [ordered]@{ part = 'Report done only with evidence'; by = 'agent'; words = 'Adopt'; approved = '2026-12-02, kit session' }
                $fields = @{ id = 'DOD-002'; basis = 'agent'; strength = 'must'; origin = @($words) }
                foreach ($key in $Override.Keys) { $fields[$key] = $Override[$key] }
                New-Rule -Override $fields -Remove $Remove
            }
        }

        It 'accepts an agent rule in agent-rules.md' {
            New-StandardsFile -Name 'agent-rules' -Rules @(New-AgentRule)

            Get-Problem | Should -BeNullOrEmpty
        }

        # The types stay apart (owner, 2026-11-30): an agent rule only in its own file, and nothing else there.
        It 'reports <Case>' -ForEach @(
            @{ Case = 'an agent rule in a topic file'; Name = 'definition-of-done'; Basis = 'agent'; Expected = "*basis 'agent'*only in agent-rules.md*" }
            @{ Case = 'a kit default in agent-rules.md'; Name = 'agent-rules'; Basis = 'preference'; Expected = "*agent-rules.md holds only agent rules*basis 'preference'*" }
        ) {
            New-StandardsFile -Name $Name -Rules @(New-AgentRule -Override @{ basis = $Basis })

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }

        # ADR-0103, from decision 17's test: an agent rule quotes its approver's adopting words, so ratified can't stand in.
        It 'reports an agent rule with no origin, though ratified' {
            New-StandardsFile -Name 'agent-rules' -Rules @(New-AgentRule -Override @{ ratified = 'owner, 2026-10-26' } -Remove 'origin')

            $problems = @(Get-Problem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike "*agent rule*origin*approver's*words*"
        }

        # ADR-0103: an agent rule is the owner's, ranked with the kit defaults, so it sits in his layer and cites him.
        It 'reports an agent rule in the outside layer' {
            New-StandardsFile -Name 'agent-rules' -Rules @(New-AgentRule -Override @{ layer = 'outside' })

            (Get-Problem | ForEach-Object Message) | Should -BeLike "*basis 'agent' can't have layer 'outside'*"
        }

        It 'reports an agent rule that cites neither the owner nor an ADR' {
            New-StandardsFile -Name 'agent-rules' -Rules @(New-AgentRule -Override @{
                    sources = @('https://learn.microsoft.com/dotnet/fundamentals/code-analysis/overview, retrieved 2026-11-01')
                })

            (Get-Problem | ForEach-Object Message) | Should -BeLike "*basis 'agent'*owner*ADR*"
        }
    }

    # ADR-0090 decision 17 (the owner, 2026-11-29): an agent's proposal isn't a rule. It lives in docs/proposals, keeps
    # a strength from its own wording, and has no enforcement, until the owner adopts or drops it.
    Context 'proposals' {
        BeforeAll {
            function New-Proposal {
                param([hashtable] $Override = @{}, [string[]] $Remove = @())

                $proposal = [ordered]@{
                    id        = 'STY-015'
                    statement = 'Test projects are left out of the XML documentation requirement.'
                    strength  = 'should'
                    sources   = @('ADR-0007')
                    origin    = @([ordered]@{ part = 'Test projects are left out'; by = 'agent'; proposed = '2026-11-15, PR 89' })
                }
                foreach ($key in $Override.Keys) { $proposal[$key] = $Override[$key] }
                foreach ($key in $Remove) { $proposal.Remove($key) }
                $proposal
            }

            function New-ProposalsFile {
                param([string] $Name = 'code-style', [object[]] $Proposals = @(New-Proposal))

                $frontMatter = ConvertTo-Yaml ([ordered]@{ topic = $Name; proposals = $Proposals })
                Set-Content -Path (Join-Path $script:proposals "$Name.md") -Value "---`n$frontMatter---`n`n# $Name proposals`n"
            }

            function Get-ProposalProblem {
                @(Get-RuleSourceProblem -StandardsPath $script:standards -AdrPath $script:adr -ProposalsPath $script:proposals)
            }
        }

        BeforeEach {
            $script:proposals = Join-Path $TestDrive "proposals-$(New-Guid)"
            New-Item -ItemType Directory -Path $script:proposals | Out-Null
            New-StandardsFile
        }

        It 'accepts a proposal with a strength from its wording and no enforcement' {
            New-ProposalsFile

            Get-ProposalProblem | Should -BeNullOrEmpty
        }

        It 'reports a proposal <Case>' -ForEach @(
            @{ Case = 'with enforcement'; Override = @{ enforcement = @([ordered]@{ kind = 'gate'; in = @('kit'); how = 'ci: a check' }) }; Remove = @(); Expected = '*proposal*no enforcement*' }
            @{ Case = 'with no strength'; Override = @{}; Remove = @('strength'); Expected = "*proposal*missing 'strength'*" }
            @{ Case = 'with strength maybe'; Override = @{ strength = 'maybe' }; Remove = @(); Expected = "*strength 'maybe'*must, should, consider*" }
            @{ Case = 'with no statement'; Override = @{}; Remove = @('statement'); Expected = "*proposal*missing 'statement'*" }
            @{ Case = 'with no origin'; Override = @{}; Remove = @('origin'); Expected = "*proposal*missing 'origin'*" }
            @{ Case = 'whose origin part has no proposed date'; Override = @{ origin = @([ordered]@{ part = 'p'; by = 'agent'; proposed = 'PR 89' }) }; Remove = @(); Expected = "*proposed 'PR 89'*YYYY-MM-DD, where*" }
            @{ Case = 'whose id a rule uses'; Override = @{ id = 'GIT-001' }; Remove = @(); Expected = "*GIT-001*already used*git.md*" }
            @{ Case = 'whose origin isn''t a list'; Override = @{ origin = 'an agent' }; Remove = @(); Expected = "*proposal's origin must be a list*" }
            @{ Case = 'whose origin part isn''t an agent''s'; Override = @{ origin = @([ordered]@{ part = 'p'; by = 'owner'; proposed = '2026-11-15, PR 89' }) }; Remove = @(); Expected = "*proposal's origin part*by 'owner'*agent*" }
            @{ Case = 'whose origin part has no part'; Override = @{ origin = @([ordered]@{ by = 'agent'; proposed = '2026-11-15, PR 89' }) }; Remove = @(); Expected = "*proposal's origin part has no 'part'*" }
        ) {
            New-ProposalsFile -Proposals @(New-Proposal -Override $Override -Remove $Remove)

            $problems = @(Get-ProposalProblem)

            $problems.Count | Should -Be 1
            $problems[0].Message | Should -BeLike $Expected
        }
    }

    Context 'runner' {
        BeforeEach {
            Mock Write-Host {}
        }

        It 'returns 0 and says so when every rule is traceable' {
            New-StandardsFile

            Invoke-RuleSourceCheck -StandardsPath $script:standards -AdrPath $script:adr | Should -Be 0
            Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*1 rule*traceable*' }
        }

        It 'returns 1 and prints each problem with its file and rule id' {
            New-StandardsFile -Rules @(New-Rule -Override @{ sources = @('owner') })

            Invoke-RuleSourceCheck -StandardsPath $script:standards -AdrPath $script:adr | Should -Be 1
            Should -Invoke Write-Host -ParameterFilter { "$Object" -like '*git.md*GIT-001*owner, YYYY-MM-DD*' }
        }

        It 'exits 1 when run as a script against a broken rule' {
            New-StandardsFile -Rules @(New-Rule -Remove 'enforcement')
            $script = Join-Path $PSScriptRoot '..' 'Test-RuleSources.ps1'

            $output = pwsh -NoProfile -File $script -StandardsPath $script:standards -AdrPath $script:adr 2>&1 | Out-String

            $LASTEXITCODE | Should -Be 1 -Because $output
            $output | Should -Match 'enforcement'
        }
    }
}
