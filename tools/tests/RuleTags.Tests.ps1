#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

# ADR-0090 decision 13: a test that enforces a rule names it, as an xUnit trait ([Trait("Rule", "SEC-008")]) or a Pester
# tag (-Tag 'SUP-011'), and Test-TestReport.ps1 and Invoke-KitTests.ps1 judge its failure by those rules' strengths. A
# test that enforces a must rule too names it as well, so its failure still fails.

BeforeDiscovery {
    Import-Module powershell-yaml
    Import-Module (Join-Path $PSScriptRoot '..' 'KitFrontMatter.psm1') -Force
    $standards = Join-Path $PSScriptRoot '..' '..' 'docs' 'standards'
    $rules = @(foreach ($file in Get-ChildItem -Path $standards -Filter '*.md' -File) {
            @((Read-FrontMatter -Path $file.FullName)['rules']) | Where-Object { "$($_['status'])" -ne 'retired' }
        })
    $strengthOf = @{}
    foreach ($rule in $rules) { $strengthOf["$($rule['id'])"] = "$($rule['strength'])" }
    function Get-How($Rule, [string] $Kind) {
        @(@($Rule['enforcement']) | Where-Object { $_ -is [System.Collections.IDictionary] -and (-not $Kind -or $_['kind'] -eq $Kind) } | ForEach-Object { "$($_['how'])" })
    }

    # The should rules whose gates say a test's Rule trait or Pester tag warns for them.
    $warnThroughTests = @($rules | Where-Object { "$($_['strength'])" -eq 'should' -and ((Get-How $_ 'gate') -match '\(its (Rule trait|Pester tag)') } |
            ForEach-Object { "$($_['id'])" })

    # Review round 10 of PR 152: a must rule whose enforcement says a should rule's gates, tests or checks check it
    # ("SEC-009's gates check the sample") has those tests as its own, so they name it too. A text that says the gate
    # isn't this rule's ("TST-007's gate, not this rule's") doesn't count.
    $delegations = @(foreach ($rule in $rules | Where-Object { "$($_['strength'])" -eq 'must' }) {
            foreach ($how in Get-How $rule) {
                foreach ($match in [regex]::Matches($how, "(?<id>[A-Z]{2,4}-\d{3})'s (gates?|tests?|checks?)(?!, not this rule's)")) {
                    $other = $match.Groups['id'].Value
                    if ($strengthOf[$other] -eq 'should') { @{ Must = "$($rule['id'])"; Should = $other } }
                }
            }
        })
}

Describe 'Rule traits and tags' {
    BeforeAll {
        $root = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        $strengths = Get-Content -Raw -LiteralPath (Join-Path $root 'tools' 'rule-strength.json') | ConvertFrom-Json -AsHashtable
        $id = '[A-Z]{2,4}-\d{3}'
        $sources = @(Get-ChildItem -Path (Join-Path $root 'sample'), (Join-Path $root 'tools' 'AppTests'), (Join-Path $root 'fixtures') -Recurse -Filter '*.cs' -File |
                Where-Object { $_.FullName -notmatch '[\\/](bin|obj)[\\/]' })

        # Every rule ID a C# test names in a Rule trait, with the file it's in.
        $traits = @(foreach ($file in $sources) {
                foreach ($match in [regex]::Matches((Get-Content -Raw -LiteralPath $file.FullName), "\[Trait\(""Rule"", ""(?<id>[^""]*)""\)\]")) {
                    [pscustomobject]@{ Id = $match.Groups['id'].Value; File = $file.Name }
                }
            })
        # Each Pester -Tag list's rule IDs. Invoke-KitTests.Tests.ps1 tags its fixtures' tests inside strings, and this
        # file names a tag in a comment; neither is a kit test's tag, so both are left out.
        $tagLists = @(foreach ($file in Get-ChildItem -Path (Join-Path $root 'tools' 'tests') -Filter '*.Tests.ps1' -File | Where-Object Name -NotIn 'Invoke-KitTests.Tests.ps1', 'RuleTags.Tests.ps1') {
                foreach ($match in [regex]::Matches((Get-Content -Raw -LiteralPath $file.FullName), "-Tag\s+(?<list>'[^']*'(\s*,\s*'[^']*')*)")) {
                    $ids = @([regex]::Matches($match.Groups['list'].Value, "'(?<tag>[^']*)'") | ForEach-Object { $_.Groups['tag'].Value } | Where-Object { $_ -cmatch "^$id$|^[A-Z]{2,4}-\d+$" })
                    if ($ids) { [pscustomobject]@{ File = $file.Name; Ids = $ids } }
                }
            })
        $named = @($traits) + @($tagLists | ForEach-Object { $list = $_; $list.Ids | ForEach-Object { [pscustomobject]@{ Id = $_; File = $list.File } } })

        # Each C# test's own text, with the Rule traits that judge it: its class's and its own. A test starts at the
        # comments and attributes above its [Fact] or [Theory] and runs to the next test or class; its class is the
        # nearest class declared before it at a smaller indent, so a nested class doesn't take the outer class's traits
        # away. A test also cites the rules its assertions check without naming them: a Problem Details media type, as
        # the literal or a constant named ProblemJson, is API-002's (review rounds 9 and 10 of PR 152).
        # The guard reads only text: it can't see a must rule a helper in another file asserts, so adding the rule's
        # trait, not dropping its ID from a comment, is the fix when a test does check it.
        $implied = @{ 'API-002' = 'application/problem\+json|\bProblemJson\b' }
        $indentOf = { param([string] $Line) [regex]::Match($Line, '^\s*').Value.Length }
        $tests = @(foreach ($file in $sources) {
                $lines = @(Get-Content -LiteralPath $file.FullName)
                $walkBack = { param($at) $s = $at; while ($s -gt 0 -and $lines[$s - 1] -match '^\s*(\[|//|$)') { $s-- }; $s }
                $classes = @(for ($i = 0; $i -lt $lines.Count; $i++) {
                        if ($lines[$i] -match '^\s*(\w+\s+)*class\s+\w+' -and $lines[$i] -notmatch '^\s*//') {
                            $start = & $walkBack $i
                            $own = @($lines[$start..$i] | ForEach-Object { [regex]::Matches($_, '\[Trait\("Rule", "(?<id>[^"]*)"\)\]') } | ForEach-Object { $_.Groups['id'].Value })
                            [pscustomobject]@{ Start = $start; Indent = & $indentOf $lines[$i]; Traits = $own }
                        }
                    })
                $attributes = @(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*\[(Fact|Theory)\b') { $i } })
                $starts = @($attributes | ForEach-Object { & $walkBack $_ } | Select-Object -Unique)
                $bounds = @(@($starts) + @($classes | ForEach-Object Start) | Sort-Object -Unique)
                foreach ($start in $starts) {
                    $next = @($bounds | Where-Object { $_ -gt $start } | Select-Object -First 1)
                    $end = if ($next) { $next[0] - 1 } else { $lines.Count - 1 }
                    $text = $lines[$start..$end] -join "`n"
                    $indent = & $indentOf $lines[@($attributes | Where-Object { $_ -ge $start } | Select-Object -First 1)[0]]
                    $class = @($classes | Where-Object { $_.Start -lt $start -and $_.Indent -lt $indent } | Select-Object -Last 1)
                    $classTraits = if ($class) { @($class[0].Traits) } else { @() }
                    $own = @([regex]::Matches($text, '\[Trait\("Rule", "(?<id>[^"]*)"\)\]') | ForEach-Object { $_.Groups['id'].Value })
                    $body = $text -replace '\[Trait\("Rule", "[^"]*"\)\]', ''
                    $cited = @(@([regex]::Matches($body, "\b$id\b") | ForEach-Object Value) + @($implied.Keys | Where-Object { $body -match $implied[$_] }) | Select-Object -Unique)
                    $name = [regex]::Match($text, '\b(?:public|internal)\s+(?:async\s+)?\S+\s+(?<name>\w+)\s*\(').Groups['name'].Value
                    [pscustomobject]@{ File = $file.Name; Path = [IO.Path]::GetRelativePath($root, $file.FullName) -replace '\\', '/'; Name = $name; Rules = @(@($classTraits) + @($own) | Select-Object -Unique); Cited = $cited }
                }
            })
    }

    # Reviews 8 and 9 of PR 152: a test tagged only with should rules warns when it fails, so a must rule it also checks
    # would stop failing; and a test names every must rule it enforces (docs/code-review.md). So a tagged test that
    # cites a must rule (in a comment, a because, a message or an assertion the guard knows) names it in a trait too.
    It 'names, in a trait, every must rule a tagged test cites' {
        $missed = @(foreach ($test in $tests | Where-Object { $_.Rules }) {
                foreach ($cited in $test.Cited | Where-Object { $_ -cnotin $test.Rules -and $strengths.ContainsKey($_) -and $strengths[$_]['strength'] -eq 'must' }) {
                    "$($test.File) $($test.Name) cites $cited"
                }
            })

        $missed | Should -BeNullOrEmpty
    }

    It 'names only rules the strengths file lists, and none retired' {
        $unknown = @($named | Where-Object { -not $strengths.ContainsKey($_.Id) -or $strengths[$_.Id]['strength'] -in 'retired', 'consider' } |
                ForEach-Object { "$($_.Id) in $($_.File)" })

        $unknown | Should -BeNullOrEmpty
    }

    # A should rule whose gate says it warns through a test's Rule trait or Pester tag has a test that names it, so the
    # gate's text and the tests can't drift apart (CRF-003). Which rules those are is read from the gates themselves.
    It 'gives each should rule whose gate warns through a test''s trait or tag at least one test that names it: <Rule>' -ForEach @($warnThroughTests | ForEach-Object { @{ Rule = $_ } }) {
        @($named | Where-Object Id -CEQ $Rule) | Should -Not -BeNullOrEmpty -Because "$Rule's gate says a test names it"
    }

    # Review round 10 of PR 152: a must rule whose gates are a should rule's tests ("SEC-009's gates check the sample")
    # keeps them failing, so every C# test and every Pester tag list that names the should rule names the must rule too.
    It 'names <Must> beside <Should> on every test, since <Must> says <Should>''s tests check it' -ForEach $delegations {
        $missed = @(@($tests | Where-Object { $_.Rules -ccontains $Should -and $_.Rules -cnotcontains $Must } | ForEach-Object { "$($_.File) $($_.Name)" }) +
            @($tagLists | Where-Object { $_.Ids -ccontains $Should -and $_.Ids -cnotcontains $Must } | ForEach-Object { "$($_.File) -Tag $($_.Ids -join ', ')" }))

        $missed | Should -BeNullOrEmpty
    }

    # The owner, 2026-11-27 ("Fix gap, keep failing"): SEC-008's and SEC-017's shared host checks fail in every app. A
    # Rule trait would let an app's profile skip them (SEC-018 and SEC-017 hold only where has-sign-in, and SEC-018's
    # scope is web-api) or a should rule turn them into warnings, so they name no rule, and a test that names no rule
    # always fails (Test-TestReport.ps1; review round 11 of PR 152).
    It 'leaves the checks that must fail everywhere with no Rule trait: <File> <Name>' -ForEach @(
        @{ File = 'tools/AppTests/Functional/TokenTests.cs'; Name = '*' }
        # SEC-017's fallback policy checks, which the same ruling covers (review round 12 of PR 152).
        @{ File = 'tools/AppTests/Functional/AuthorizationTests.cs'; Name = '*' }
        @{ File = 'tools/AppTests/Functional/OpenApiDocumentTests.cs'; Name = 'TheDocumentSaysEveryProtectedOperationNeedsABearerTokenAndMayAnswer401Or403' }
        # The owner, 2026-11-28 ("Always fail"): it makes CI fail, not skip, the SQL Server tests, some of must rules (ADR-0090 decision 15).
        @{ File = 'sample/tests/Bookmarks.IntegrationTests/SqlServerTestDatabaseTests.cs'; Name = 'WithoutDockerACiRunFails' }
    ) {
        $checks = @($tests | Where-Object { $_.Path -eq $File -and $_.Name -like $Name })

        $checks | Should -Not -BeNullOrEmpty
        @($checks | Where-Object { $_.Rules } | ForEach-Object { "$($_.Name): $($_.Rules -join ', ')" }) | Should -BeNullOrEmpty
    }

    # The lists themselves, as the tests above get them, so a parse break that empties one fails here.
    It 'reads the rules a test names from the gates, so the tests above can''t pass by finding none' -ForEach @(@{ Warn = $warnThroughTests; Delegated = $delegations }) {
        $Warn.Count | Should -BeGreaterOrEqual 5
        # Three since the owner's policy of 2026-11-29 moved a delegating must rule to a proposal.
        $Delegated.Count | Should -BeGreaterOrEqual 3
    }
}
