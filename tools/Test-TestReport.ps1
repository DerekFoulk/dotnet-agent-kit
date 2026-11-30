#Requires -Version 7.6
<#
.SYNOPSIS
    Judges a test run's xUnit XML reports by the rules their tests enforce: a failed test of a should rule warns, and
    every other failure fails (ADR-0090 decision 13).

.DESCRIPTION
    CI runs every test once, with coverage, and each test module ignores only its "a test failed" exit code (2), so a
    crash, an aborted run or a bad option still fails the test step itself. Each module writes xUnit's XML report
    (--report-xunit-xml), which keeps every test's traits. This check reads every report under -Path and judges each
    failed test by the rules it names in its "Rule" traits ([Trait("Rule", "SEC-008")]):
      - every rule a should rule: a warning annotation per rule, through Write-RuleFinding, and the check passes;
      - any rule a must rule, or no rule at all: the failure is written and the check fails;
      - a rule the app profile rules out: skipped with a notice, through Write-RuleFinding.
    An error outside any test (a fixture's setup or cleanup) fails, and so does a folder with no xUnit report, since a
    run that wrote none proves nothing. A rule the strengths file doesn't list throws, so a typo can't turn a failure
    into a warning.

    xUnit's v2+ XML format, which --report-xunit-xml writes:
      https://xunit.net/docs/format-xml-v2  retrieved 2026-11-28

.PARAMETER Path
    The test results folder: dotnet test's --results-directory.

.PARAMETER StrengthPath
    The rule strengths file. Defaults to rule-strength.json beside KitRuleStrength.psm1.

.PARAMETER ProfilePath
    The app's profile. Defaults to docs/app-profile.md in the workspace (Write-RuleFinding).

.EXAMPLE
    ./tools/Test-TestReport.ps1 -Path TestResults
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $Path, [string] $StrengthPath, [string] $ProfilePath)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module -Name (Join-Path $PSScriptRoot 'KitRuleStrength.psm1') -Force

# The first line of a failure's message, which names what went wrong.
function Get-FailureLine([System.Xml.XmlNode] $Node) {
    $message = $Node.SelectSingleNode('failure/message')
    $text = if ($message) { "$($message.InnerText)".Trim() } else { '' }
    ($text -split "`r?`n", 2)[0]
}

$reports = @(Get-ChildItem -LiteralPath $Path -Recurse -Filter '*.xml' -File | Where-Object {
        $reader = [System.Xml.XmlReader]::Create($_.FullName)
        try { $null = $reader.MoveToContent(); $reader.LocalName -ceq 'assemblies' } finally { $reader.Dispose() }
    })
if (-not $reports) {
    Write-Host "$Path holds no xUnit report, so it's unknown whether any test passed. Run dotnet test with --report-xunit-xml." -ForegroundColor Red
    exit 1
}

$failures = 0
$warnings = 0
$skipped = 0
foreach ($report in $reports) {
    [xml] $xml = Get-Content -Raw -LiteralPath $report.FullName
    foreach ($runError in @($xml.SelectNodes('//errors/error'))) {
        Write-Host "$($report.Name): $($runError.GetAttribute('type')) $($runError.GetAttribute('name')) failed: $(Get-FailureLine $runError)" -ForegroundColor Red
        $failures++
    }
    foreach ($test in @($xml.SelectNodes('//test[@result="Fail"]'))) {
        $message = "$($test.GetAttribute('name')) failed: $(Get-FailureLine $test)"
        $rules = @($test.SelectNodes('traits/trait[@name="Rule"]') | ForEach-Object { $_.GetAttribute('value') } | Select-Object -Unique)
        if (-not $rules) {
            Write-Host "$message (it names no rule, so it fails whatever the rules' strengths)" -ForegroundColor Red
            $failures++
            continue
        }
        $counts = $false
        # A test every one of whose rules the app profile rules out, or is a proposal (ADR-0090 decision 17), is skipped,
        # not a should rule's warning.
        $skips = @($rules | Where-Object { Get-RuleSkip -Id $_ -Path $StrengthPath -ProfilePath $ProfilePath })
        foreach ($rule in $rules) {
            if (Write-RuleFinding -Id $rule -Message $message -Path $StrengthPath -ProfilePath $ProfilePath) { $counts = $true }
        }
        if ($counts) { $failures++ } elseif ($skips.Count -eq $rules.Count) { $skipped++ } else { $warnings++ }
    }
}

if ($failures) {
    Write-Host "`n$failures failure(s) fail the tests; $warnings failed test(s) of should rules are warnings, and $skipped of rules the app profile rules out, or of proposals, are skipped." -ForegroundColor Red
    exit 1
}
"No failure fails the tests: $warnings warning(s) and $skipped skipped, across $($reports.Count) report(s)."
exit 0
