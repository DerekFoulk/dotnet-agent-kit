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

function Get-TestMatrixProblem {
    param([Parameter(Mandatory)] [string] $Solution)
}
