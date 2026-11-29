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
        $unit = "$($project.Name).Tests"
        if ($project.Name -like '*.Domain' -and $unit -notin $names) {
            New-Problem -File $project.Path -Message "$($project.Name) has no unit test project: add $unit (TST-003)."
        }
    }
}
