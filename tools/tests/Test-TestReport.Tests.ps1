#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

# ADR-0090 decision 13: CI runs every test once, with each module ignoring only its "a test failed" exit code (2), so a
# crash still fails the run, and xUnit writes its XML report, which keeps each test's traits. Test-TestReport.ps1 then
# judges the failures: a failed test whose rules are all should rules is a warning, and any other failure fails.
Describe 'Test-TestReport.ps1' {
    BeforeAll {
        $script:check = Join-Path $PSScriptRoot '..' 'Test-TestReport.ps1'

        # The rules these tests name, in a strengths file of their own, as KitRuleStrength.Tests.ps1 does.
        $script:strengths = Join-Path $TestDrive 'rule-strength.json'
        @{
            'SEC-008' = @{ strength = 'should'; scope = @('core'); when = @() }
            'SEC-017' = @{ strength = 'must'; scope = @('core'); when = @() }
            'OPS-010' = @{ strength = 'should'; scope = @('web-api'); when = @() }
        } | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $script:strengths

        # One xUnit v2+ XML report, as --report-xunit-xml writes it, in a module's own folder (per-module layout).
        function New-Report {
            param([string] $Results, [string] $Module = 'App.Tests', [object[]] $Tests = @(), [string] $Errors = '')
            $folder = Join-Path $Results $Module 'net10.0_x64'
            New-Item -ItemType Directory -Path $folder -Force | Out-Null
            $body = foreach ($test in $Tests) {
                $traits = if ($test['Rules']) {
                    '<traits>' + (($test['Rules'] | ForEach-Object { "<trait name=`"Rule`" value=`"$_`" />" }) -join '') + '</traits>'
                }
                $failure = if ($test['Result'] -eq 'Fail') { "<failure exception-type=`"Xunit.Sdk.FailException`"><message>$($test['Message'])</message></failure>" }
                "<test name=`"$($test['Name'])`" type=`"App.Tests.T`" method=`"M`" result=`"$($test['Result'])`" time=`"0.01`">$traits$failure</test>"
            }
            $errors = if ($Errors) { "<errors><error type=`"assembly-cleanup`" name=`"App.Tests`"><failure><message>$Errors</message></failure></error></errors>" } else { '<errors />' }
            Set-Content -LiteralPath (Join-Path $folder 'run.xunit.xml') -Value "<assemblies schema-version=`"3`"><assembly name=`"$Module.dll`"><collection name=`"c`">$($body -join '')</collection>$errors</assembly></assemblies>"
            # The coverage report beside it is XML too, and isn't a test report.
            Set-Content -LiteralPath (Join-Path $folder 'coverage.cobertura.xml') -Value '<coverage line-rate="1" />'
        }

        function Invoke-Check {
            param([string] $Results, [string] $ProfilePath = (Join-Path $TestDrive 'no-profile.md'))
            $output = & pwsh -NoProfile -File $script:check -Path $Results -StrengthPath $script:strengths -ProfilePath $ProfilePath 2>&1 | Out-String
            [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $output }
        }

        $script:pass = @{ Name = 'App.Tests.T.Passes'; Result = 'Pass' }
    }

    BeforeEach {
        $script:results = Join-Path $TestDrive "results-$(New-Guid)"
    }

    It 'passes when every test passed' {
        New-Report -Results $results -Tests @($pass)

        (Invoke-Check -Results $results).ExitCode | Should -Be 0
    }

    It 'warns, and passes, when the only failed test enforces a should rule' {
        New-Report -Results $results -Tests @($pass, @{ Name = 'App.Tests.T.RejectsAnExpiredToken'; Result = 'Fail'; Rules = @('SEC-008'); Message = 'Expected 401' })

        $run = Invoke-Check -Results $results

        $run.ExitCode | Should -Be 0 -Because $run.Output
        $run.Output | Should -Match '::warning::SEC-008: App\.Tests\.T\.RejectsAnExpiredToken failed: Expected 401'
        $run.Output | Should -Match '1 warning\(s\) and 0 skipped'
    }

    It 'fails when a failed test <Case>' -ForEach @(
        @{ Case = 'enforces a must rule'; Rules = @('SEC-017') }
        @{ Case = 'enforces a must rule and a should rule'; Rules = @('SEC-008', 'SEC-017') }
        @{ Case = 'names no rule'; Rules = @() }
    ) {
        New-Report -Results $results -Tests @(@{ Name = 'App.Tests.T.Breaks'; Result = 'Fail'; Rules = $Rules; Message = 'Expected true' })

        $run = Invoke-Check -Results $results

        $run.ExitCode | Should -Be 1 -Because $run.Output
        $run.Output | Should -Match 'App\.Tests\.T\.Breaks failed: Expected true'
    }

    It 'judges every module''s report, not only the first' {
        New-Report -Results $results -Module 'A.Tests' -Tests @(@{ Name = 'A.Tests.T.Warns'; Result = 'Fail'; Rules = @('SEC-008'); Message = 'm' })
        New-Report -Results $results -Module 'B.Tests' -Tests @(@{ Name = 'B.Tests.T.Breaks'; Result = 'Fail'; Rules = @('SEC-017'); Message = 'm' })

        (Invoke-Check -Results $results).ExitCode | Should -Be 1
    }

    It 'fails on an error outside any test, such as a fixture''s cleanup' {
        New-Report -Results $results -Tests @($pass) -Errors 'Cleanup threw'

        $run = Invoke-Check -Results $results

        $run.ExitCode | Should -Be 1
        $run.Output | Should -Match 'Cleanup threw'
    }

    It 'fails when the results hold no xUnit report, so a run that wrote none proves nothing' {
        New-Item -ItemType Directory -Path $results | Out-Null
        Set-Content -LiteralPath (Join-Path $results 'coverage.cobertura.xml') -Value '<coverage line-rate="1" />'

        $run = Invoke-Check -Results $results

        $run.ExitCode | Should -Be 1
        $run.Output | Should -Match 'no xUnit report'
    }

    It 'fails on a rule the strengths file doesn''t list, so a typo can''t turn a failure into a warning' {
        New-Report -Results $results -Tests @(@{ Name = 'App.Tests.T.Typo'; Result = 'Fail'; Rules = @('SEC-0080'); Message = 'm' })

        $run = Invoke-Check -Results $results

        $run.ExitCode | Should -Be 1
        $run.Output | Should -Match 'SEC-0080'
    }

    It 'skips, with a notice, a should rule the app profile rules out' {
        $appProfile = Join-Path $TestDrive 'app-profile.md'
        Set-Content -LiteralPath $appProfile -Value "App types: maui`n"
        New-Report -Results $results -Tests @(@{ Name = 'App.Tests.T.Alive'; Result = 'Fail'; Rules = @('OPS-010'); Message = 'm' })

        $run = Invoke-Check -Results $results -ProfilePath $appProfile

        $run.ExitCode | Should -Be 0 -Because $run.Output
        $run.Output | Should -Match '::notice::OPS-010 skipped'
        # Review round 8 of PR 152: counted as skipped, not as a should rule's warning.
        $run.Output | Should -Match '0 warning\(s\) and 1 skipped'
    }
}
