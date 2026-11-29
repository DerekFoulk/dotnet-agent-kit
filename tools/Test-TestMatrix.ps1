#Requires -Version 7.6
<#
.SYNOPSIS
    Reports a production project in the solution that lacks the test projects TST-003's test matrix requires
    (GAP-027, ADR-0099).

.EXAMPLE
    ./tools/Test-TestMatrix.ps1 -Solution dotnet-agent-kit.slnx
#>
[CmdletBinding()]
param(
    [string] $Solution,
    [string] $RuleStatusPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module -Name (Join-Path $PSScriptRoot 'KitSolution.psm1') -Force
Import-Module -Name (Join-Path $PSScriptRoot 'KitRuleStatus.psm1') -Force

# Rule is the rule a problem breaks, whose status decides whether it fails the check (ADR-0089).
function New-Problem {
    param([string] $Message, [string] $File, [string] $Rule = 'TST-003')
    [pscustomobject]@{ Message = $Message; File = $File; Rule = $Rule }
}

function Get-TestMatrixProblem {
    param([Parameter(Mandatory)] [string] $Solution)

    $projects = @(foreach ($listed in Get-SolutionProject -Solution $Solution) {
            [pscustomobject]@{
                Name = [IO.Path]::GetFileNameWithoutExtension($listed.Path)
                Path = $listed.Path.Replace('\', '/')
                FullPath = $listed.FullPath
            }
        })
    $names = @($projects | ForEach-Object Name)
    foreach ($project in $projects | Where-Object { -not (Test-TestSideProject -Name $_.Name) }) {
        # A listed project that isn't there is a broken solution, which breaks no rule and always fails.
        if (-not (Test-Path -LiteralPath $project.FullPath -PathType Leaf)) {
            New-Problem -File $Solution -Rule '' -Message "$($project.Path) is in the solution but isn't there; fix the solution file."
            continue
        }
        $unit = "$($project.Name).Tests"
        if ($project.Name -like '*.Domain' -and $unit -notin $names) {
            New-Problem -File $project.FullPath -Message "$($project.Name) has no unit test project: add $unit (TST-003)."
        }
    }
}

# Prints every problem and returns 0 when every production project has its test projects, otherwise 1. While TST-003
# is proposed, each of its problems is a warning, on the project's file, and doesn't fail the check (ADR-0089).
function Invoke-TestMatrixCheck {
    param([Parameter(Mandatory)] [string] $Solution, [string] $RuleStatusPath)

    $problems = @(Get-TestMatrixProblem -Solution $Solution)
    # GitHub reads an annotation's file relative to the repo root, where CI runs the check.
    $here = (Get-Location).ProviderPath
    $counted = @($problems | Where-Object {
            if (-not $_.Rule) { Write-Host $_.Message -ForegroundColor Red; return $true }
            $file = [IO.Path]::GetRelativePath($here, $_.File).Replace('\', '/')
            Write-RuleFinding -Id $_.Rule -Message $_.Message -Path $RuleStatusPath -File $file
        }).Count

    if ($counted) {
        # A missing project is a broken solution, summed up apart, so the summary blames TST-003 only for its own.
        $broken = @($problems | Where-Object { -not $_.Rule }).Count
        $missing = $counted - $broken
        if ($broken) { Write-Host "`n$broken project(s) the solution lists aren't there, in $Solution; fix the solution file." -ForegroundColor Red }
        if ($missing) { Write-Host "`n$missing test matrix problem(s) in $Solution. Add the test projects each part needs (TST-003)." -ForegroundColor Red }
        return 1
    }
    if ($problems) {
        Write-Host "`n$($problems.Count) test matrix problem(s) in $Solution, shown as warnings because TST-003 is proposed; they'll fail the check once it's accepted." -ForegroundColor Yellow
        return 0
    }

    Write-Host "Every production project in $Solution has the test projects TST-003 requires." -ForegroundColor Green
    0
}

# Run when invoked as a script; stay quiet when dot-sourced (the tests do that).
if ($MyInvocation.InvocationName -ne '.') {
    if (-not $Solution) { throw 'Give the solution file to read, with -Solution.' }
    exit (Invoke-TestMatrixCheck -Solution $Solution -RuleStatusPath $RuleStatusPath)
}
