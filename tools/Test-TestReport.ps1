#Requires -Version 7.6
<#
.SYNOPSIS
    Judges a test run's xUnit XML reports: any failed test fails the check.

.PARAMETER Path
    The test results folder.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $Path, [string] $StrengthPath, [string] $ProfilePath)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$failed = 0
foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -Filter '*.xml' -File) {
    [xml] $xml = Get-Content -Raw -LiteralPath $file.FullName
    if ($xml.DocumentElement.Name -ne 'assemblies') { continue }
    $failed += @($xml.SelectNodes('//test[@result="Fail"]')).Count
}
exit $(if ($failed) { 1 } else { 0 })
