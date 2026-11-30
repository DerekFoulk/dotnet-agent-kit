#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

Describe 'Test-CodeShape.ps1' {
    BeforeAll {
        . (Join-Path $PSScriptRoot '..' 'Test-CodeShape.ps1')
        $script:fixtures = Join-Path $PSScriptRoot 'fixtures' 'CodeShape'
        $script:kitRoot = Join-Path $PSScriptRoot '..' '..'
    }

    Context 'reading the projects' {
        BeforeAll {
            $script:projects = @(Get-CodeShapeProject -Solution (Join-Path $script:fixtures 'Deep.slnx'))
        }

        It 'lists each C# project, and skips one in another language' {
            $script:projects | ForEach-Object { Split-Path $_.name -Leaf } | Should -Be 'Deep.csproj'
        }

        It "takes the project's source files from MSBuild's Compile items" {
            $script:projects[0].files | ForEach-Object { Split-Path $_ -Leaf } | Should -Be 'Deep.cs'
        }

        It "takes the project's preprocessor symbols from its DefineConstants" {
            $script:projects[0].defines | Should -Contain 'KIT_FIXTURE'
        }

        # Review 1 of GAP-019: with TargetFrameworks, the outer evaluation has no Compile items.
        It 'reads a project with several target frameworks through its first one' {
            $multi = @(Get-CodeShapeProject -Solution (Join-Path $script:fixtures 'Multi.slnx'))

            $multi[0].files | ForEach-Object { Split-Path $_ -Leaf } | Should -Be 'Multi.cs'
        }

        # The kit's solutions are .slnx, and the check reads them as every kit script does (KitSolution.psm1).
        It 'refuses a .sln, saying how to convert it' {
            $solution = Join-Path $TestDrive 'Old.sln'
            Push-Location $TestDrive
            try { dotnet new sln -n Old --format sln *> $null } finally { Pop-Location }

            { Get-CodeShapeProject -Solution $solution } | Should -Throw "*Old.sln isn't a .slnx solution*migrate*"
        }
    }

    Context 'running the check' {
        It 'fails a solution that breaks a limit, naming the place in MSBuild error format' {
            $result = Invoke-CodeShapeCheck -Solution (Join-Path $script:fixtures 'Deep.slnx') -KitRoot $script:kitRoot

            $result.ExitCode | Should -Be 1
            $result.Output | Should -Match '[\\/]Deep\.cs\(7,74\): error CRF011: Run nests 5 levels deep; the limit is 3 \(CRF-011\)\. \[.*Deep\.csproj\]$'
        }

        It 'passes a solution within every limit' {
            $result = Invoke-CodeShapeCheck -Solution (Join-Path $script:fixtures 'Tidy.slnx') -KitRoot $script:kitRoot

            $result.ExitCode | Should -Be 0
            $result.Output | Should -Be 'Code shape (CRF-011, STY-013, STY-021): 1 project, 1 file, no findings.'
        }

        # Review 1 of GAP-019: a tool that doesn't build is a broken check, not a finding in the code.
        It "stops with the build's errors when the kit's tool doesn't build" {
            { Invoke-CodeShapeCheck -Solution (Join-Path $script:fixtures 'Tidy.slnx') -KitRoot (Join-Path $script:fixtures 'BrokenKit') } |
                Should -Throw "*The kit's code shape tool didn't build*The fixture's tool doesn't build*"
        }
    }

    # ADR-0089, ADR-0090: a should rule's findings are warnings that don't fail the check; a must rule's fail it. Each
    # finding's rule is its error code (CRF011 is CRF-011). The statuses come from a fixture, not the real rules.
    Context 'a finding of a should rule' {
        BeforeAll {
            function New-StrengthFile([string] $Crf011) {
                $path = Join-Path $TestDrive "rule-strength-$(New-Guid).json"
                Set-Content -LiteralPath $path -Value "{ ""CRF-011"": { ""strength"": ""$Crf011"", ""scope"": [""core""], ""when"": [] }, ""STY-013"": { ""strength"": ""must"", ""scope"": [""core""], ""when"": [] } }"
                $path
            }
            $script:shapeLine = 'C:\app\Deep.cs(7,74): error CRF011: Run nests 5 levels deep; the limit is 3 (CRF-011). [C:\app\Deep.csproj]'
            $script:nullableLine = 'C:\app\Deep.cs(1,1): error STY013: #nullable changes the nullable context the project sets; nullable stays on in every file (STY-013). [C:\app\Deep.csproj]'
        }

        BeforeEach {
            Mock Write-Host {}
            Mock Write-Host {} -ModuleName KitRuleStrength
        }

        It 'warns, and passes, on a CRF-011 breach while CRF-011 is a should rule' {
            Write-CodeShapeResult -ExitCode 1 -Output $script:shapeLine -RuleStrengthPath (New-StrengthFile 'should') | Should -Be 0

            Should -Invoke Write-Host -ModuleName KitRuleStrength -Times 1 -Exactly -ParameterFilter { "$Object" -ceq "::warning file=C%3A/app/Deep.cs,line=7,col=74::CRF-011: $script:shapeLine" }
            Should -Invoke Write-Host -ParameterFilter { "$Object" -match '1 code shape finding.*warning.*should rule' }
        }

        # ADR-0090: where the app's profile rules the rule out, the check says so, and calls nothing a warning.
        It 'passes, and says CRF-011 doesn''t apply, in an app its scope leaves out' {

            $workspace = Join-Path $TestDrive "workspace-$(New-Guid)"
            New-Item -ItemType Directory -Path (Join-Path $workspace 'docs') | Out-Null
            Set-Content -LiteralPath (Join-Path $workspace 'docs' 'app-profile.md') -Value 'App types: maui'
            $strengths = Join-Path $TestDrive "rule-strength-$(New-Guid).json"
            Set-Content -LiteralPath $strengths -Value '{ "CRF-011": { "strength": "must", "scope": ["web-api"], "when": [] }, "STY-013": { "strength": "must", "scope": ["core"], "when": [] } }'
            $saved = $env:GITHUB_WORKSPACE
            try { $env:GITHUB_WORKSPACE = $workspace; $result = Write-CodeShapeResult -ExitCode 1 -Output $script:shapeLine -RuleStrengthPath $strengths }
            finally { $env:GITHUB_WORKSPACE = $saved }
            $result | Should -Be 0
            Should -Invoke Write-Host -ParameterFilter { "$Object" -match "1 code shape finding.*not judged.*rule doesn't apply to this app" }
            Should -Invoke Write-Host -Times 0 -ParameterFilter { "$Object" -match 'should rule' }
        }
        It 'names the not-judged findings beside <Case>' -ForEach @(
            @{ Case = 'a failing one'; Sty013 = 'must'; Exit = 1; Expected = "1 code shape finding\(s\) fail the check; 1 more not judged, because their rule doesn't apply to this app" }
            @{ Case = 'a warning'; Sty013 = 'should'; Exit = 0; Expected = "1 code shape finding\(s\), shown as warnings.*; 1 more not judged, because their rule doesn't apply to this app" }
        ) {
            $workspace = Join-Path $TestDrive "workspace-$(New-Guid)"
            New-Item -ItemType Directory -Path (Join-Path $workspace 'docs') | Out-Null
            Set-Content -LiteralPath (Join-Path $workspace 'docs' 'app-profile.md') -Value 'App types: maui'
            $strengths = Join-Path $TestDrive "rule-strength-$(New-Guid).json"
            Set-Content -LiteralPath $strengths -Value "{ ""CRF-011"": { ""strength"": ""must"", ""scope"": [""web-api""], ""when"": [] }, ""STY-013"": { ""strength"": ""$Sty013"", ""scope"": [""core""], ""when"": [] } }"
            $saved = $env:GITHUB_WORKSPACE
            try { $env:GITHUB_WORKSPACE = $workspace; $result = Write-CodeShapeResult -ExitCode 1 -Output "$script:shapeLine`n$script:nullableLine" -RuleStrengthPath $strengths }
            finally { $env:GITHUB_WORKSPACE = $saved }

            $result | Should -Be $Exit
            Should -Invoke Write-Host -ParameterFilter { "$Object" -match $Expected }
        }
        It 'fails on the same breach while CRF-011 is a must rule' {
            Write-CodeShapeResult -ExitCode 1 -Output $script:shapeLine -RuleStrengthPath (New-StrengthFile 'must') | Should -Be 1

            Should -Invoke Write-Host -ModuleName KitRuleStrength -Times 1 -Exactly -ParameterFilter { "$Object" -ceq $script:shapeLine -and $ForegroundColor -eq 'Red' }
        }

        It 'still fails on a breach of a must rule, here STY-013 in the fixture''s strengths, beside a CRF-011 warning' {
            Write-CodeShapeResult -ExitCode 1 -Output "$script:shapeLine`n$script:nullableLine" -RuleStrengthPath (New-StrengthFile 'should') | Should -Be 1

            Should -Invoke Write-Host -ModuleName KitRuleStrength -Times 1 -Exactly -ParameterFilter { "$Object" -ceq $script:nullableLine -and $ForegroundColor -eq 'Red' }
            Should -Invoke Write-Host -ModuleName KitRuleStrength -Times 1 -Exactly -ParameterFilter { "$Object" -ceq "::warning file=C%3A/app/Deep.cs,line=7,col=74::CRF-011: $script:shapeLine" }
            Should -Invoke Write-Host -ParameterFilter { "$Object" -match '1 code shape finding.*fail.*1 more.*warning' }
        }

        # Review of the branch: the warning names its place, relative to the folder the check runs in (the repo root), so
        # it shows inline on the diff. GitHub's warning command takes file, line and col:
        #   https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-commands  retrieved 2026-11-18
        It 'names the finding''s file, relative to where the check runs, with its line and column' {
            $line = (Join-Path $TestDrive 'src' 'Deep.cs') + '(7,74): error CRF011: Run nests 5 levels deep; the limit is 3 (CRF-011). [x.csproj]'
            Push-Location -LiteralPath $TestDrive
            try {
                Write-CodeShapeResult -ExitCode 1 -Output $line -RuleStrengthPath (New-StrengthFile 'should') | Should -Be 0
            }
            finally { Pop-Location }

            Should -Invoke Write-Host -ModuleName KitRuleStrength -Times 1 -Exactly -ParameterFilter { "$Object" -ceq "::warning file=src/Deep.cs,line=7,col=74::CRF-011: $line" }
        }

        It 'throws for a finding whose rule the statuses don''t list, so a new code can''t pass unseen' {
            $unknown = 'C:\app\Deep.cs(1,1): error XYZ001: Something new. [C:\app\Deep.csproj]'

            { Write-CodeShapeResult -ExitCode 1 -Output $unknown -RuleStrengthPath (New-StrengthFile 'should') } | Should -Throw '*XYZ-001*'
        }

        It 'passes through a clean run, and keeps any other exit code the tool gives' {
            Write-CodeShapeResult -ExitCode 0 -Output 'Code shape (CRF-011, STY-013, STY-021): 1 project, 1 file, no findings.' -RuleStrengthPath (New-StrengthFile 'should') | Should -Be 0
            Should -Invoke Write-Host -ParameterFilter { "$Object" -ceq 'Code shape (CRF-011, STY-013, STY-021): 1 project, 1 file, no findings.' }

            Write-CodeShapeResult -ExitCode 2 -Output 'Usage: Kit.CodeShape [--files] <manifest.json>' -RuleStrengthPath (New-StrengthFile 'should') | Should -Be 2
        }

        # Errs toward failing: a run that failed with no finding to judge is a broken check.
        It 'fails a run that exited 1 with no finding it can read' {
            Write-CodeShapeResult -ExitCode 1 -Output 'Unhandled exception.' -RuleStrengthPath (New-StrengthFile 'should') | Should -Be 1
        }

        It 'reads a finding''s rule from its error code: <Code> is <Rule>' -ForEach @(
            @{ Code = 'CRF011'; Rule = 'CRF-011' }
            @{ Code = 'STY013'; Rule = 'STY-013' }
            @{ Code = 'ABC123'; Rule = 'ABC-123' }
        ) {
            ConvertTo-CodeShapeRuleId -Code $Code | Should -BeExactly $Rule
        }

        # Review of the branch: a new error code in Kit.CodeShape needs a rule the statuses list, or the check throws.
        It 'maps every error code Kit.CodeShape prints to a rule in the kit''s rule-strength.json' {
            $codes = Get-Content -Raw -LiteralPath (Join-Path $script:kitRoot 'tools/CodeShape/src/Kit.CodeShape/RuleCodes.cs')
            $listed = @([regex]::Matches($codes, 'const string \w+ = "(?<code>[A-Z]+\d+)";') | ForEach-Object { $_.Groups['code'].Value })
            $statuses = Get-Content -Raw -LiteralPath (Join-Path $script:kitRoot 'tools/rule-strength.json') | ConvertFrom-Json

            $listed.Count | Should -BeGreaterThan 1
            foreach ($code in $listed) {
                $statuses.PSObject.Properties.Name | Should -Contain (ConvertTo-CodeShapeRuleId -Code $code) -Because "Kit.CodeShape prints $code"
            }
        }

        # Review of the branch: a mutant that always exits 0 survived this file. The script's exit code is the gate.
        It 'exits 1 as a script on a CRF-011 breach while CRF-011 is a must rule' {
            $script = Join-Path $PSScriptRoot '..' 'Test-CodeShape.ps1'

            $output = pwsh -NoProfile -File $script -Solution (Join-Path $script:fixtures 'Deep.slnx') -RuleStrengthPath (New-StrengthFile 'must') 2>&1 | Out-String

            $LASTEXITCODE | Should -Be 1 -Because $output
            $output | Should -Match '(?m)^.*Deep\.cs\(7,74\): error CRF011: Run nests 5 levels deep'
            $output | Should -Not -Match '::warning'
        }

        It 'exits 0 as a script, with the warning annotation, on a CRF-011 breach while CRF-011 is a should rule' {
            $script = Join-Path $PSScriptRoot '..' 'Test-CodeShape.ps1'
            $statuses = New-StrengthFile 'should'

            # The check runs from the repo root, as CI runs it, whatever folder the tests were started from.
            Push-Location -LiteralPath (Resolve-Path -LiteralPath $script:kitRoot).ProviderPath
            try {
                $output = pwsh -NoProfile -File $script -Solution (Join-Path $script:fixtures 'Deep.slnx') -RuleStrengthPath $statuses 2>&1 | Out-String
                $exit = $LASTEXITCODE
            }
            finally { Pop-Location }

            $exit | Should -Be 0 -Because $output
            $output | Should -Match '(?m)^::warning file=tools/tests/fixtures/CodeShape/Deep/Deep\.cs,line=7,col=74::CRF-011: .*Deep\.cs\(7,74\): error CRF011: Run nests 5 levels deep'
        }

        # A #nullable directive is STY-013's, a should, so it warns (ADR-0090 decision 17). An unlabelled ! and a hand-made
        # generated marker are STY-005's, agent rules the owner adopted on 2026-11-30 ("Make it and the exemption 'agent
        # rules'"), a must, so they fail. The kit's own rule-strength.json decides.
        It 'warns on a #nullable directive (STY-013) and fails an unlabelled ! and a generated marker (STY-005), by the kit''s strengths' {
            $script = Join-Path $PSScriptRoot '..' 'Test-CodeShape.ps1'

            Push-Location -LiteralPath (Resolve-Path -LiteralPath $script:kitRoot).ProviderPath
            try {
                $output = pwsh -NoProfile -File $script -Solution (Join-Path $script:fixtures 'Nullable.slnx') 2>&1 | Out-String
                $exit = $LASTEXITCODE
            }
            finally { Pop-Location }

            $exit | Should -Not -Be 0 -Because $output
            $output | Should -Match '(?m)^::warning file=tools/tests/fixtures/CodeShape/Nullable/Legacy\.cs,line=3,col=1::STY-013: .*Legacy\.cs\(3,1\): error STY013: #nullable changes'
            $output | Should -Match 'Legacy\.cs\(8,\d+\): error STY005: The null-forgiving operator needs'
            $output | Should -Match 'Marked\.g\.cs\(1,1\): error STY005: The file is marked as generated code'
            $output | Should -Not -Match 'STY021|STY-021'
        }
    }

    Context "CRF-011's numbers" {
        It 'match the limits the check enforces' {
            $limits = Get-Content -Raw (Join-Path $script:kitRoot 'tools/CodeShape/src/Kit.CodeShape/Limits.cs')
            $craft = Get-Content -Raw (Join-Path $script:kitRoot 'docs/standards/craft.md')
            $statement = [regex]::Match($craft, '(?m)^  - id: CRF-011\r?\n    statement: "(?<s>[^"]+)"').Groups['s'].Value

            $enforced = 'NestingDepth', 'StatementsPerMember', 'LinesPerFile', 'MembersPerType', 'PublicTypesPerFile', 'Lcom4' |
                ForEach-Object { [regex]::Match($limits, "const int $_ = (\d+);").Groups[1].Value }
            # The statement spells out one, as prose does; any other number is in digits.
            $stated = 'nesting to (\d+) levels', '(\d+) statements per member', '(\d+) lines per file', '(\d+) members per type',
                '(\w+) public types? per file', 'LCOM4 of (\d+)' |
                ForEach-Object { [regex]::Match($statement, $_).Groups[1].Value } |
                ForEach-Object { $_ -eq 'one' ? '1' : $_ }

            $stated | Should -Be $enforced
            $enforced | Should -Not -Contain ''
        }

        # CRF-008 stated these numbers as aims until the rules audit (D-items, 2026-11-13) left them to CRF-011 alone
        # (CRF-003: one source); a copy in CRF-008 would drift again.
        It "aren't restated in CRF-008" {
            # CRF-008 is a proposal since the owner's policy of 2026-11-29.
            $craft = Get-Content -Raw (Join-Path $script:kitRoot 'docs/proposals/craft.md')
            $statement = [regex]::Match($craft, '(?m)^  - id: CRF-008\r?\n    statement: "(?<s>[^"]+)"').Groups['s'].Value
            $statement | Should -Not -BeNullOrEmpty -Because 'the test must find CRF-008 to check it'

            $statement | Should -Not -Match 'nesting|statements per|lines per file|LCOM4'
        }
    }
}
