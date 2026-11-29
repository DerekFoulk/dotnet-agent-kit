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
    }

    It 'names only rules the strengths file lists, and none retired' {
        $unknown = @($named | Where-Object { -not $strengths.ContainsKey($_.Id) -or $strengths[$_.Id]['strength'] -in 'retired', 'consider' } |
                ForEach-Object { "$($_.Id) in $($_.File)" })

        $unknown | Should -BeNullOrEmpty
    }

    # The should rules whose gate is a test, from ADR-0090 decision 13's inventory: each has a test that names it, so
    # its failure warns where no must rule shares the test.
    It 'gives each should rule whose gate is a test at least one test that names it: <Rule>' -ForEach @(
        'API-006', 'CRF-017', 'DAT-002', 'DAT-005', 'DAT-015', 'OPS-010', 'SEC-008', 'SEC-009', 'SEC-010', 'UI-002', 'UI-003',
        'TST-007', 'SUP-009', 'SUP-010', 'SUP-011' | ForEach-Object { @{ Rule = $_ } }
    ) {
        @($named | Where-Object Id -CEQ $Rule) | Should -Not -BeNullOrEmpty -Because "$Rule's gate is a test"
    }
}
