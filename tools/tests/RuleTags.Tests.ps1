#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

# ADR-0090 decision 13: a test that enforces a rule names it, as an xUnit trait ([Trait("Rule", "SEC-008")]) or a Pester
# tag (-Tag 'SUP-011'), and Test-TestReport.ps1 and Invoke-KitTests.ps1 judge its failure by those rules' strengths. A
# test that enforces a must rule too names it as well, so its failure still fails.
Describe 'Rule traits and tags' {
    BeforeAll {
        $root = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        $strengths = Get-Content -Raw -LiteralPath (Join-Path $root 'tools' 'rule-strength.json') | ConvertFrom-Json -AsHashtable
        $id = '[A-Z]{2,4}-\d{3}'

        # Every rule ID a C# test names in a Rule trait, with the file it's in.
        $traits = @(foreach ($file in Get-ChildItem -Path (Join-Path $root 'sample'), (Join-Path $root 'tools' 'AppTests'), (Join-Path $root 'fixtures') -Recurse -Filter '*.cs' -File |
                Where-Object { $_.FullName -notmatch '[\\/](bin|obj)[\\/]' }) {
                foreach ($match in [regex]::Matches((Get-Content -Raw -LiteralPath $file.FullName), "\[Trait\(""Rule"", ""(?<id>[^""]*)""\)\]")) {
                    [pscustomobject]@{ Id = $match.Groups['id'].Value; File = $file.Name }
                }
            })
        # Every rule ID a Pester test names in its -Tag list. Invoke-KitTests.Tests.ps1 tags its fixtures' tests inside
        # strings, and this file names a tag in a comment; neither is a kit test's tag, so both are left out.
        $tags = @(foreach ($file in Get-ChildItem -Path (Join-Path $root 'tools' 'tests') -Filter '*.Tests.ps1' -File | Where-Object Name -NotIn 'Invoke-KitTests.Tests.ps1', 'RuleTags.Tests.ps1') {
                foreach ($match in [regex]::Matches((Get-Content -Raw -LiteralPath $file.FullName), "-Tag\s+(?<list>'[^']*'(\s*,\s*'[^']*')*)")) {
                    foreach ($tag in [regex]::Matches($match.Groups['list'].Value, "'(?<tag>[^']*)'")) {
                        $value = $tag.Groups['tag'].Value
                        if ($value -cmatch "^$id$|^[A-Z]{2,4}-\d+$") { [pscustomobject]@{ Id = $value; File = $file.Name } }
                    }
                }
            })
        $named = @($traits + $tags)

        # Each C# test's own text, with the Rule traits that judge it: its class's and its own. A test starts at the
        # comments and attributes above its [Fact] or [Theory] and runs to the next test or class; a class's traits are
        # the ones above its declaration, and judge only the tests after it. A test also cites the rules its assertions
        # check without naming them: an application/problem+json assertion is API-002's (review round 9 of PR 152).
        # The guard reads only text: it can't see a must rule a helper in another file asserts, so adding the rule's
        # trait, not dropping its ID from a comment, is the fix when a test does check it.
        $implied = @{ 'API-002' = 'application/problem\+json' }
        $tests = @(foreach ($file in Get-ChildItem -Path (Join-Path $root 'sample'), (Join-Path $root 'tools' 'AppTests'), (Join-Path $root 'fixtures') -Recurse -Filter '*.cs' -File |
                Where-Object { $_.FullName -notmatch '[\\/](bin|obj)[\\/]' }) {
                $lines = @(Get-Content -LiteralPath $file.FullName)
                $walkBack = { param($at) $s = $at; while ($s -gt 0 -and $lines[$s - 1] -match '^\s*(\[|//)') { $s-- }; $s }
                $classes = @(for ($i = 0; $i -lt $lines.Count; $i++) {
                        if ($lines[$i] -match '^\s*(\w+\s+)*class\s+\w+' -and $lines[$i] -notmatch '^\s*//') {
                            $start = & $walkBack $i
                            $own = @($lines[$start..$i] | ForEach-Object { [regex]::Matches($_, '\[Trait\("Rule", "(?<id>[^"]*)"\)\]') } | ForEach-Object { $_.Groups['id'].Value })
                            [pscustomobject]@{ Start = $start; Traits = $own }
                        }
                    })
                $starts = @(@(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*\[(Fact|Theory)\b') { & $walkBack $i } }) | Select-Object -Unique)
                $bounds = @(@($starts) + @($classes | ForEach-Object Start) | Sort-Object -Unique)
                foreach ($start in $starts) {
                    $next = @($bounds | Where-Object { $_ -gt $start } | Select-Object -First 1)
                    $end = if ($next) { $next[0] - 1 } else { $lines.Count - 1 }
                    $text = $lines[$start..$end] -join "`n"
                    $class = @($classes | Where-Object Start -LT $start | Select-Object -Last 1)
                    $classTraits = if ($class) { @($class[0].Traits) } else { @() }
                    $own = @([regex]::Matches($text, '\[Trait\("Rule", "(?<id>[^"]*)"\)\]') | ForEach-Object { $_.Groups['id'].Value })
                    $body = $text -replace '\[Trait\("Rule", "[^"]*"\)\]', ''
                    $cited = @(@([regex]::Matches($body, "\b$id\b") | ForEach-Object Value) + @($implied.Keys | Where-Object { $body -match $implied[$_] }) | Select-Object -Unique)
                    $name = [regex]::Match($text, '\b(?:public|internal)\s+(?:async\s+)?\S+\s+(?<name>\w+)\s*\(').Groups['name'].Value
                    [pscustomobject]@{ File = $file.Name; Name = $name; Rules = @(@($classTraits) + @($own) | Select-Object -Unique); Cited = $cited }
                }
            })

        # The should rules whose gates say a test's Rule trait or Pester tag warns for them.
        Import-Module powershell-yaml
        Import-Module (Join-Path $PSScriptRoot '..' 'KitFrontMatter.psm1') -Force
        $warnThroughTests = @(foreach ($file in Get-ChildItem -Path (Join-Path $root 'docs' 'standards') -Filter '*.md' -File) {
                foreach ($rule in @((Read-FrontMatter -Path $file.FullName)['rules'])) {
                    if ("$($rule['strength'])" -ne 'should' -or "$($rule['status'])" -eq 'retired') { continue }
                    $hows = @(@($rule['enforcement']) | Where-Object { $_ -is [System.Collections.IDictionary] -and $_['kind'] -eq 'gate' } | ForEach-Object { "$($_['how'])" })
                    if ($hows -match '\(its (Rule trait|Pester tag)') { "$($rule['id'])" }
                }
            })    }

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
    It 'gives each should rule whose gate warns through a test''s trait or tag at least one test that names it: <Rule>' -ForEach @(
        & {
            Import-Module powershell-yaml
            Import-Module (Join-Path $PSScriptRoot '..' 'KitFrontMatter.psm1') -Force
            foreach ($file in Get-ChildItem -Path (Join-Path $PSScriptRoot '..' '..' 'docs' 'standards') -Filter '*.md' -File) {
                foreach ($rule in @((Read-FrontMatter -Path $file.FullName)['rules'])) {
                    if ("$($rule['strength'])" -ne 'should' -or "$($rule['status'])" -eq 'retired') { continue }
                    $hows = @(@($rule['enforcement']) | Where-Object { $_ -is [System.Collections.IDictionary] -and $_['kind'] -eq 'gate' } | ForEach-Object { "$($_['how'])" })
                    if ($hows -match '\(its (Rule trait|Pester tag)') { @{ Rule = "$($rule['id'])" } }
                }
            }
        }
    ) {
        @($named | Where-Object Id -CEQ $Rule) | Should -Not -BeNullOrEmpty -Because "$Rule's gate says a test names it"
    }
    # Review round 9 of PR 152: the list itself, read the same way, so a parse break that empties it fails here.
    It 'reads such rules from the gates, so the test above can''t pass by finding none' {
        $warnThroughTests.Count | Should -BeGreaterThan 5
    }
}
