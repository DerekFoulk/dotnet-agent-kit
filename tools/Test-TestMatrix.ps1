#Requires -Version 7.6
<#
.SYNOPSIS
    Reports a production project in the solution that lacks the test projects TST-003's test matrix requires
    (GAP-027, ADR-0099). TST-003's strength decides how a problem counts: at must, as it is now, it fails the check; at
    should it's a warning on the project's file and the check passes; and where the app's profile rules TST-003 out, the
    problems are summed up as not judged (ADR-0089, ADR-0090). -RuleStrengthPath names another rule-strength.json and
    -ProfilePath another app profile, for tests.

.EXAMPLE
    ./tools/Test-TestMatrix.ps1 -Solution dotnet-agent-kit.slnx
#>
[CmdletBinding()]
param(
    [string] $Solution,
    [string] $RuleStrengthPath,
    [string] $ProfilePath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module -Name (Join-Path $PSScriptRoot 'KitSolution.psm1') -Force
Import-Module -Name (Join-Path $PSScriptRoot 'KitRuleStrength.psm1') -Force

# Rule is the rule a problem breaks, whose strength decides whether it fails the check (ADR-0089, ADR-0090).
function New-Problem {
    param([string] $Message, [string] $File, [string] $Rule = 'TST-003')
    [pscustomobject]@{ Message = $Message; File = $File; Rule = $Rule }
}

# The brief's test matrix (§6.7) as a tool can read it: the test kinds each part of an app needs, by the last segment
# of the project's name. Unit means the project's own <name>.Tests; the other kinds are shared test projects.
$script:Parts = @(
    [pscustomobject]@{ Ending = '.Domain'; Needs = @('Unit') }
    [pscustomobject]@{ Ending = '.Application'; Needs = @('Unit', 'Functional') }
    [pscustomobject]@{ Ending = '.Infrastructure'; Needs = @('Integration') }
    # Endpoints, a module's own or the API's, are tested through the host.
    [pscustomobject]@{ Ending = '.Api'; Needs = @('Functional') }
    [pscustomobject]@{ Ending = '.Presentation'; Needs = @('Functional') }
    # The contract: the OpenAPI snapshot and ContractTypeTests are shared checks in FunctionalTests (proposals API-003 and SEC-013).
    [pscustomobject]@{ Ending = '.Contracts'; Needs = @('Functional') }
    # Aspire's service defaults: the host wiring (telemetry, health, resilience) the shared host checks test.
    [pscustomobject]@{ Ending = '.ServiceDefaults'; Needs = @('Functional') }
    # An Aspire AppHost only starts the app's hosts, which carry the tests: Aspire testing drives it from a functional
    # or E2E project (templates/app-intake.json), so it needs no test project of its own.
    [pscustomobject]@{ Ending = '.AppHost'; Needs = @() }
)

# The name endings that make a project one of an app's layers, as the shared architecture tests read them
# (s_layerEndings in tools/AppTests/Architecture/DeclarationTests.cs, the source; Test-TestMatrix.Tests.ps1 checks the
# two agree). A solution with a layer needs an Architecture.Tests project, where those tests are compiled.
$script:LayerEndings = '.Domain', '.Contracts', '.Application', '.Infrastructure', '.Api', '.Web', '.Presentation'

# Each shared kind of test project, by its name's ending, and what the message says the part needs.
$script:SharedKinds = @{
    Functional = [pscustomobject]@{ Pattern = '*.FunctionalTests'; Needs = 'needs functional tests' }
    Integration = [pscustomobject]@{ Pattern = '*.IntegrationTests'; Needs = 'needs integration tests' }
    E2E = [pscustomobject]@{ Pattern = '*.E2E.Tests'; Needs = 'is a web UI and needs browser tests' }
}

# The check reads C# projects only; other kinds (a database, compose or JavaScript project) have other tests.
$script:ProjectExtension = '.csproj'

# A web UI's own files: Razor components (.razor) or Razor pages and views (.cshtml). Its browser tests are UI-002's.
$script:WebUiExtensions = '.razor', '.cshtml'

function Test-WebUiProject([string] $ProjectFile) {
    [bool] (Get-ProjectOwnFile -Folder (Split-Path -Parent $ProjectFile) | Where-Object Extension -In $script:WebUiExtensions |
            Select-Object -First 1)
}

function Test-LayerProject([string] $Name) {
    [bool] ($script:LayerEndings | Where-Object { $Name.EndsWith($_, [StringComparison]::Ordinal) })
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
    # The file system's own path, not a PowerShell drive's or one relative to here, which .NET can't read.
    $solutionFile = (Resolve-Path -LiteralPath $Solution).ProviderPath
    # The projects the matrix judges: C# production projects, not UI projects (ARC-010: no test project can load one,
    # and their UI tests are GAP-032's). A listed project that isn't there is a broken solution, which breaks no rule
    # and always fails.
    $judged = [Collections.Generic.List[object]]::new()
    foreach ($project in $projects) {
        if ([IO.Path]::GetExtension($project.Path) -ne $script:ProjectExtension -or (Test-TestSideProject -Name $project.Name)) { continue }
        if (-not (Test-Path -LiteralPath $project.FullPath -PathType Leaf)) {
            New-Problem -File $solutionFile -Rule '' -Message "$($project.Path) is in the solution but isn't there; fix the solution file."
            continue
        }
        if (Get-UiProjectKind -Xml ([xml] (Get-Content -LiteralPath $project.FullPath -Raw))) { continue }
        $judged.Add($project)
    }

    $layered = @($judged | Where-Object { Test-LayerProject -Name $_.Name } | ForEach-Object Name | Sort-Object)
    if ($layered -and -not ($names | Where-Object { $_ -like '*.Architecture.Tests' })) {
        New-Problem -File $solutionFile -Message "The solution has layered projects ($($layered -join ', ')) and no *.Architecture.Tests project: add one (TST-003)."
    }

    foreach ($project in $judged) {
        # Rows combine: a layer that is also a web UI needs what each needs. A project of no part, neither a layer nor a
        # web UI (a console tool, a worker, a library), is one project and its tests (ARC-009).
        $part = @($script:Parts | Where-Object { $project.Name.EndsWith($_.Ending, [StringComparison]::Ordinal) })
        $needs = @(
            $part | ForEach-Object Needs
            if (Test-WebUiProject -ProjectFile $project.FullPath) { 'E2E' }
        )
        if (-not $part -and -not $needs -and -not (Test-LayerProject -Name $project.Name)) { $needs = @('Unit') }
        foreach ($kind in $needs) {
            if ($kind -eq 'Unit') {
                $unit = "$($project.Name).Tests"
                if ($unit -notin $names) {
                    New-Problem -File $project.FullPath -Message "$($project.Name) has no unit test project: add $unit (TST-003)."
                }
                continue
            }
            $shared = $script:SharedKinds[$kind]
            if (-not ($names | Where-Object { $_ -like $shared.Pattern })) {
                New-Problem -File $project.FullPath -Message "$($project.Name) $($shared.Needs), and the solution has no $($shared.Pattern) project: add one (TST-003)."
            }
        }
    }
}

# Prints every problem and returns 0 when every production project has its test projects, otherwise 1. While TST-003
# is a should, each of its problems is a warning, on the project's file, and doesn't fail the check (ADR-0089, ADR-0090).
function Invoke-TestMatrixCheck {
    param([Parameter(Mandatory)] [string] $Solution, [string] $RuleStrengthPath, [string] $ProfilePath)

    $problems = @(Get-TestMatrixProblem -Solution $Solution)
    # GitHub reads an annotation's file relative to the repo root, where CI runs the check.
    $here = (Get-Location).ProviderPath
    $counted = @($problems | Where-Object {
            if (-not $_.Rule) { Write-Host $_.Message -ForegroundColor Red; return $true }
            $file = [IO.Path]::GetRelativePath($here, $_.File).Replace('\', '/')
            Write-RuleFinding -Id $_.Rule -Message $_.Message -Path $RuleStrengthPath -ProfilePath $ProfilePath -File $file
        }).Count

    if ($counted) {
        # A missing project is a broken solution, summed up apart, so the summary blames TST-003 only for its own.
        $broken = @($problems | Where-Object { -not $_.Rule }).Count
        $missing = $counted - $broken
        if ($broken) { Write-Host "`n$broken project(s) the solution lists aren't there, in $Solution; fix the solution file." -ForegroundColor Red }
        if ($missing) { Write-Host "`n$missing test matrix problem(s) in $Solution. Add the test projects each part needs (TST-003)." -ForegroundColor Red }
        return 1
    }
    $skip = if ($problems) { Get-RuleSkip -Id 'TST-003' -Path $RuleStrengthPath -ProfilePath $ProfilePath }
    if ($skip) {
        Write-Host "`n$($problems.Count) test matrix problem(s) in $Solution not judged: TST-003 doesn't apply to this app ($skip)." -ForegroundColor Yellow
        return 0
    }
    if ($problems) {
        Write-Host "`n$($problems.Count) test matrix problem(s) in $Solution, shown as warnings because TST-003 is a should; they'd fail the check at must." -ForegroundColor Yellow
        return 0
    }

    Write-Host "Every production project in $Solution has the test projects TST-003 requires." -ForegroundColor Green
    0
}

# Run when invoked as a script; stay quiet when dot-sourced (the tests do that).
if ($MyInvocation.InvocationName -ne '.') {
    if (-not $Solution) { throw 'Give the solution file to read, with -Solution.' }
    exit (Invoke-TestMatrixCheck -Solution $Solution -RuleStrengthPath $RuleStrengthPath -ProfilePath $ProfilePath)
}
