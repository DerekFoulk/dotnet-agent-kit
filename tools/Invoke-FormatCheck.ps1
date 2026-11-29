#Requires -Version 7.6
<#
.SYNOPSIS
    CI's format check: dotnet format --verify-no-changes on a solution, project or folder.

.PARAMETER Path
    The solution, solution filter, project or folder to check. Restore it first: the check runs with --no-restore.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $Path)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$PSNativeCommandUseErrorActionPreference = $false
dotnet format $Path --verify-no-changes --no-restore
exit $LASTEXITCODE
