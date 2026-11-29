#Requires -Version 7.6
<#
.SYNOPSIS
    CI's format check: dotnet format --verify-no-changes on a solution, project or folder, leaving out the analyzer
    and compiler IDs that stay warnings (ADR-0090 decision 13).

.DESCRIPTION
    dotnet format --verify-no-changes fails on a compiler warning, such as a nullable one, which a should rule's
    diagnostics keep as a warning in the build. So the check leaves out every ID the rule strengths file says stays a
    warning (Get-WarningDiagnostic, KitRuleStrength.psm1), and the build's warning shows it on the pull request
    instead. Every other finding fails, as before. The strengths file is the kit's own copy, beside this script, so the
    kit version an app pins decides, as for every check (ADR-0089).

.PARAMETER Path
    The solution, solution filter, project or folder to check. Restore it first: the check runs with --no-restore.

.PARAMETER StrengthPath
    The rule strengths file. Defaults to rule-strength.json beside this script.

.EXAMPLE
    ./tools/Invoke-FormatCheck.ps1 -Path dotnet-agent-kit.slnx
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $Path, [string] $StrengthPath)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module -Name (Join-Path $PSScriptRoot 'KitRuleStrength.psm1') -Force
$warnings = @(Get-WarningDiagnostic -Path $StrengthPath)
$exclude = @(if ($warnings.Count) { '--exclude-diagnostics'; $warnings })

# dotnet format's exit code is the check's answer, so it mustn't become pwsh's error first.
$PSNativeCommandUseErrorActionPreference = $false
dotnet format $Path --verify-no-changes --no-restore @exclude
exit $LASTEXITCODE
