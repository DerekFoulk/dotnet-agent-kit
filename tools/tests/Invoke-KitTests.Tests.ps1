#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

# Invoke-KitTests.ps1 is the kit's one way to run its script tests locally (ADR-0092): always in a child pwsh, so
# nothing Pester does reaches the caller's session. Twice, a run in Claude Code's shared PowerShell session left a
# path variable pointing into Pester's own module folder, and a later "restore" overwrote a Pester file.

Describe 'Invoke-KitTests.ps1' {
    BeforeAll {
        $launcher = Join-Path $PSScriptRoot '..' 'Invoke-KitTests.ps1'

        # A test file in a folder of its own, holding the given Pester body.
        function New-TestFile([string] $Body, [string] $Folder = "fixture-$(New-Guid)", [string] $Name = 'Fixture.Tests.ps1') {
            $folderPath = Join-Path $TestDrive $Folder
            New-Item -ItemType Directory -Path $folderPath -Force | Out-Null
            $path = Join-Path $folderPath $Name
            [IO.File]::WriteAllText($path, $Body)
            $path
        }

        # A copy of the launcher in a repo of its own, so a run with no -Path runs that repo's tools/tests, not
        # this one's, which holds this file and would run it again without end.
        function New-FakeRepo([hashtable] $TestFiles) {
            $root = Join-Path $TestDrive "repo-$(New-Guid)"
            New-Item -ItemType Directory -Path (Join-Path $root 'tools' 'tests') -Force | Out-Null
            Copy-Item -LiteralPath $launcher -Destination (Join-Path $root 'tools' 'Invoke-KitTests.ps1')
            foreach ($name in $TestFiles.Keys) { [IO.File]::WriteAllText((Join-Path $root 'tools' 'tests' $name), $TestFiles[$name]) }
            $root
        }

        $passing = @'
Describe 'Fixture' {
    It 'one' { 1 | Should -Be 1 }
    It 'two' { 2 | Should -Be 2 }
}
'@
    }

    It 'runs a passing test file and returns its counts with exit code 0' {
        $path = New-TestFile -Body $passing

        $result = & $launcher -Path $path -Output None

        $result.Total | Should -Be 2
        $result.Passed | Should -Be 2
        $result.Failed | Should -Be 0
        $result.Broken | Should -Be 0 -Because 'Invoke-Mutant reads any broken block as a killed mutant'
        $result.ExitCode | Should -Be 0
        $LASTEXITCODE | Should -Be 0
    }

    It 'counts a failing test and exits 1' {
        $path = New-TestFile -Body "Describe 'Fixture' { It 'fails' { 1 | Should -Be 2 }; It 'passes' { 1 | Should -Be 1 } }"

        $result = & $launcher -Path $path -Output None

        $result.Failed | Should -Be 1
        $result.ExitCode | Should -Be 1
        $LASTEXITCODE | Should -Be 1
    }

    It 'counts a block that breaks outside a test and exits 1' {
        $path = New-TestFile -Body "Describe 'Fixture' { BeforeAll { throw 'setup broke' }; It 'one' { 1 | Should -Be 1 } }"

        $result = & $launcher -Path $path -Output None

        $result.Broken | Should -BeGreaterThan 0
        $result.ExitCode | Should -Be 1
    }

    # The whole point (ADR-0092): Pester runs in another process, started without the profile, so nothing it
    # does to a session reaches the caller's.
    It 'runs Pester in another process, without the profile, so a variable a test sets never reaches the caller' {
        $folder = Join-Path $TestDrive "probe-$(New-Guid)"
        $path = New-TestFile -Folder (Split-Path $folder -Leaf) -Body @'
Describe 'Fixture' {
    It 'records its process' {
        $global:KitTestsProbe = 'leaked'
        Set-Content -LiteralPath (Join-Path $PSScriptRoot 'pid.txt') -Value $PID
        Set-Content -LiteralPath (Join-Path $PSScriptRoot 'args.txt') -Value ([Environment]::GetCommandLineArgs())
    }
}
'@

        $null = & $launcher -Path $path -Output None

        Get-Variable -Name KitTestsProbe -Scope Global -ErrorAction Ignore | Should -BeNullOrEmpty
        [int] (Get-Content -LiteralPath (Join-Path $folder 'pid.txt')) | Should -Not -Be $PID
        Get-Content -LiteralPath (Join-Path $folder 'args.txt') | Should -Contain '-NoProfile'
        Get-Content -LiteralPath (Join-Path $folder 'args.txt') | Should -Contain '-NonInteractive' -Because 'a prompt would hang the run'
    }

    # ADR-0090 decision 13: a kit test that checks the kit against a rule carries the rule's ID as a tag. A failed test
    # whose rules are all should rules is a warning, so the run passes, and any other failure fails it. Failed still
    # counts every failure, since Invoke-Mutant reads it: a mutant a should rule's test notices is killed.
    Context 'a test tagged with rule IDs' {
        BeforeAll {
            $strengths = Join-Path $TestDrive 'rule-strength.json'
            @{
                'SUP-011' = @{ strength = 'should'; scope = @('core'); when = @() }
                'SEC-017' = @{ strength = 'must'; scope = @('core'); when = @() }
            } | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $strengths

            # The launcher's result, and what it wrote to the host.
            function Invoke-Tagged([string] $Body) {
                $records = @(& $launcher -Path (New-TestFile -Body $Body) -Output None -StrengthPath $strengths 6>&1)
                [pscustomobject]@{
                    Result = $records | Where-Object { $_ -isnot [System.Management.Automation.InformationRecord] } | Select-Object -Last 1
                    Host   = ($records | Where-Object { $_ -is [System.Management.Automation.InformationRecord] } | ForEach-Object { "$_" }) -join "`n"
                    Exit   = $LASTEXITCODE
                }
            }
        }

        It 'warns, and exits 0, when the only failed test is tagged with should rules, <Case>' -ForEach @(
            @{ Case = 'on the test'; Body = "Describe 'Fixture' { It 'pins workloads' -Tag 'SUP-011' { 1 | Should -Be 2 }; It 'passes' { 1 | Should -Be 1 } }" }
            @{ Case = 'on its block'; Body = "Describe 'Fixture' -Tag 'SUP-011' { It 'pins workloads' { 1 | Should -Be 2 }; It 'passes' { 1 | Should -Be 1 } }" }
        ) {
            $run = Invoke-Tagged $Body

            $run.Result.Failed | Should -Be 1
            $run.Result.Warned | Should -Be 1
            $run.Result.ExitCode | Should -Be 0 -Because $run.Host
            $run.Exit | Should -Be 0
            $run.Host | Should -Match '::warning::SUP-011: Fixture\.pins workloads failed'
        }

        It 'exits 1 when a failed test is tagged with <Case>' -ForEach @(
            @{ Case = 'a must rule'; Tags = "'SEC-017'" }
            @{ Case = 'a must rule and a should rule'; Tags = "'SUP-011', 'SEC-017'" }
            @{ Case = 'an ID the strengths file doesn''t list'; Tags = "'SUP-0110'" }
        ) {
            $run = Invoke-Tagged "Describe 'Fixture' { It 'breaks' -Tag $Tags { 1 | Should -Be 2 }; It 'passes' { 1 | Should -Be 1 } }"

            $run.Result.Warned | Should -Be 0
            $run.Result.ExitCode | Should -Be 1 -Because $run.Host
            $run.Exit | Should -Be 1
        }

        # So the kit's CI judges a should rule's failed test the same way (ADR-0090 decision 13).
        It 'is how the kit''s CI runs its script tests' {
            Import-Module powershell-yaml
            $workflow = ConvertFrom-Yaml (Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'kit-checks.reusable.yml'))
            $step = @($workflow['jobs'].Values | ForEach-Object { @($_['steps']) } | Where-Object { $_['name'] -eq 'Script tests (Pester)' })

            $step | Should -HaveCount 1
            $step[0]['run'] | Should -Be "./tools/Invoke-KitTests.ps1 -Output Detailed`n"
        }

        It 'reads a tag that isn''t a rule ID, such as Build, as no rule' {
            $run = Invoke-Tagged "Describe 'Fixture' -Tag 'Build' { It 'breaks' { 1 | Should -Be 2 } }"

            $run.Result.ExitCode | Should -Be 1
        }
    }

    It 'throws when a path doesn''t exist' {
        { & $launcher -Path (Join-Path $TestDrive "missing-$(New-Guid).Tests.ps1") -Output None } | Should -Throw '*Cannot find path*'
    }

    # Fails closed: no result is never a pass, even when the test process exits 0.
    It 'exits 1 with no counts when Pester returns no result because <Case>' -ForEach @(
        @{ Case = 'a test file ends the process with exit code 0'; Body = "[Environment]::Exit(0)`n" }
        @{ Case = 'the folder holds no test files'; Body = $null }
    ) {
        $path = if ($Body) { New-TestFile -Body $Body } else { New-Item -ItemType Directory -Path (Join-Path $TestDrive "empty-$(New-Guid)") }

        $result = & $launcher -Path $path -Output None

        $result.Returned | Should -BeFalse
        $result.ExitCode | Should -Be 1
        $LASTEXITCODE | Should -Be 1
    }

    It 'runs only the tests -FullNameFilter names' {
        $path = New-TestFile -Body $passing

        $result = & $launcher -Path $path -FullNameFilter 'Fixture.two' -Output None

        $result.Passed | Should -Be 1
        $result.NotRun | Should -Be 1
    }

    # Pester calls a run with nothing in it "Passed", and its TotalCount counts tests it didn't run. A run that
    # ran no test proves nothing, so it fails.
    It 'exits 1 when <Case>' -ForEach @(
        @{ Case = 'the filter matches no test'; Filter = @('nothing matches this*') }
        @{ Case = 'every test it runs is skipped'; Filter = @('Fixture.skipped') }
    ) {
        $path = New-TestFile -Body @'
Describe 'Fixture' {
    It 'runs' { 1 | Should -Be 1 }
    It 'skipped' -Skip { 1 | Should -Be 1 }
}
'@

        $result = & $launcher -Path $path -FullNameFilter $Filter -Output None

        $result.Passed + $result.Failed | Should -Be 0
        $result.ExitCode | Should -Be 1
        $LASTEXITCODE | Should -Be 1
    }

    # CI's pwsh steps run with 'Stop' (GitHub prepends it), so a local run must too, or a non-terminating error
    # passes here and fails there.
    It 'runs the tests with $ErrorActionPreference set to Stop, as CI does' {
        $path = New-TestFile -Body @'
Describe 'Fixture' {
    It 'stops on errors' { $ErrorActionPreference | Should -Be 'Stop' }
}
'@

        $result = & $launcher -Path $path -Output None

        $result.Passed | Should -Be 1
    }

    It 'runs every test file under its repo''s tools/tests when no -Path is given' {
        $root = New-FakeRepo @{ 'One.Tests.ps1' = $passing; 'Two.Tests.ps1' = $passing }

        $result = & (Join-Path $root 'tools' 'Invoke-KitTests.ps1') -Output None

        $result.Passed | Should -Be 4
    }

    # The caller never stands in the fake repo, so the tests see its root only if the launcher moves there.
    It 'runs the tests from its repo''s root, wherever the caller stands' {
        $root = New-FakeRepo @{ 'Where.Tests.ps1' = @'
Describe 'Fixture' {
    It 'is at the root' { (Get-Location).Path | Should -Be (Split-Path (Split-Path $PSScriptRoot)) }
}
'@ }

        $result = & (Join-Path $root 'tools' 'Invoke-KitTests.ps1') -Output None

        $result.Passed | Should -Be 1
    }

    # Pester reads a path as a wildcard pattern, where "[1]" matches "1": unescaped, "a [1]" would run "a 1".
    It 'takes a path with wildcard characters literally' {
        $guid = New-Guid
        $literal = New-TestFile -Body "Describe 'Fixture' { It 'one' { 1 | Should -Be 1 } }" -Folder "a [1] $guid"
        $null = New-TestFile -Body $passing -Folder "a 1 $guid"

        $result = & $launcher -Path (Split-Path $literal) -Output None

        $result.Passed | Should -Be 1
    }

    # Dot-sourced, a script's variables land in the caller's session: the kind of leftover generic variable
    # (such as $exitCode) that both incidents wrote through. It refuses before it sets anything but its parameters.
    It 'refuses to run dot-sourced, leaving the caller''s variables and preferences alone' {
        $path = New-TestFile -Body $passing
        $probe = @"
`$exitCode = 'mine'
try { . '$($launcher -replace "'", "''")' -Path '$($path -replace "'", "''")' -Output None } catch { 'refused' }
"exitCode=`$exitCode eap=`$ErrorActionPreference"
"@

        $printed = @(& pwsh -NoProfile -NonInteractive -Command $probe 2>&1 | ForEach-Object { "$_" })

        $printed | Should -Contain 'refused'
        $printed | Should -Contain 'exitCode=mine eap=Continue'
    }
}
