<#
.SYNOPSIS
    Checks this machine for the dotnet-agent-kit toolchain and, with -Install, installs what's missing.

.DESCRIPTION
    Required: PowerShell 7.6 or later (the current LTS), Pester 6 (runs the kit's script tests) with its signed files unchanged (on Windows; ADR-0092), powershell-yaml (reads rule metadata), Git, GitHub CLI (signed in), the .NET SDK pinned in global.json, Claude Code.
    Later in the build: VS Code with the PowerShell extension, Docker, and Docker running for the sample's database tests.

    Nothing is installed unless you pass -Install; each install command is shown first, and -WhatIf
    shows them without running them. GitHub sign-in is always yours to do (gh auth login): this script
    never handles credentials.

    Runs on Windows PowerShell 5.1 too, so a new machine can find out that it needs PowerShell 7.6 or later.
    Exit code: 0 when every required tool is ready, otherwise 1.

.PARAMETER Install
    Install each missing tool with winget (Claude Code with its official installer), one at a time.

.PARAMETER RepoRoot
    The repo whose global.json names the SDK to check. Defaults to this script's repo.

.EXAMPLE
    ./tools/Initialize-DevMachine.ps1
    Check only.

.EXAMPLE
    ./tools/Initialize-DevMachine.ps1 -Install -WhatIf
    Show what would be installed, without installing.

.EXAMPLE
    ./tools/Initialize-DevMachine.ps1 -Install
    Install what's missing, then open a new PowerShell window and run the check again.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch] $Install,
    [string] $RepoRoot
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Windows PowerShell 5.1 doesn't set $PSScriptRoot inside parameter defaults, so default it here.
if (-not $RepoRoot) {
    $RepoRoot = Split-Path -Path $PSScriptRoot -Parent
}

# True when an installed SDK satisfies the global.json pin. SDK patch numbers carry the feature band
# in their hundreds (10.0.403 is band 4, patch 3); latestPatch accepts a newer patch in the same band only.
function Test-SdkSatisfiesPin {
    param(
        [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]] $Installed,
        [Parameter(Mandatory)] [string] $Pinned,
        [Parameter(Mandatory)] [string] $RollForward
    )

    if ($RollForward -notin 'disable', 'patch', 'latestPatch') {
        throw "Unsupported rollForward '$RollForward'. The kit pins the exact SDK with rollForward disable (ADR-0104)."
    }

    $pin = [version] $Pinned
    foreach ($candidate in $Installed) {
        # Preview and RC SDKs (10.0.100-rc.2...) never satisfy the pin: global.json sets allowPrerelease false.
        $version = $null
        if (-not [version]::TryParse($candidate, [ref] $version)) {
            continue
        }
        if ($RollForward -eq 'disable') {
            if ($version -eq $pin) { return $true }
            continue
        }
        $sameBand = $version.Major -eq $pin.Major -and
            $version.Minor -eq $pin.Minor -and
            [math]::Floor($version.Build / 100) -eq [math]::Floor($pin.Build / 100)
        if ($sameBand -and $version.Build -ge $pin.Build) { return $true }
    }
    $false
}

function Get-PinnedSdk {
    param([Parameter(Mandatory)] [string] $GlobalJsonPath)

    $sdk = (Get-Content -Path $GlobalJsonPath -Raw | ConvertFrom-Json).sdk
    $rollForward = 'latestPatch'
    if ($sdk.PSObject.Properties['rollForward']) {
        $rollForward = $sdk.rollForward
    }
    [pscustomobject]@{ Version = $sdk.version; RollForward = $rollForward }
}

function Test-CommandAvailable {
    param([Parameter(Mandatory)] [string] $Name)
    [bool] (Get-Command -Name $Name -ErrorAction SilentlyContinue)
}

function Invoke-Native {
    param(
        [Parameter(Mandatory)] [string] $FilePath,
        [string[]] $Arguments = @()
    )
    # In Windows PowerShell 5.1, captured native stderr is an error record that 'Stop' would make terminating.
    # Probes write to stderr when they fail (gh auth status), so keep it as output and judge by the exit code.
    $ErrorActionPreference = 'Continue'
    $output = & $FilePath @Arguments 2>&1
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($output | ForEach-Object { "$_" }) }
}

function Test-GitHubSignIn {
    (Test-CommandAvailable -Name 'gh') -and (Invoke-Native -FilePath 'gh' -Arguments 'auth', 'status').ExitCode -eq 0
}

# docker info reaches the engine, so it fails while Docker Desktop is installed but stopped.
function Test-DockerRunning {
    (Test-CommandAvailable -Name 'docker') -and (Invoke-Native -FilePath 'docker' -Arguments 'info', '--format', '{{.ServerVersion}}').ExitCode -eq 0
}

function Test-DotNetSdk {
    param(
        [Parameter(Mandatory)] [string] $Pinned,
        [Parameter(Mandatory)] [string] $RollForward
    )
    if (-not (Test-CommandAvailable -Name 'dotnet')) {
        return $false
    }
    # Each line of `dotnet --list-sdks` reads "10.0.403 [C:\Program Files\dotnet\sdk]".
    $installed = @((Invoke-Native -FilePath 'dotnet' -Arguments '--list-sdks').Output | ForEach-Object { ($_ -split ' ')[0] })
    Test-SdkSatisfiesPin -Installed $installed -Pinned $Pinned -RollForward $RollForward
}

# The oldest PowerShell the kit's scripts run on: the current LTS (ADR-0040). Their '#Requires -Version' names it too.
function Get-MinimumPwshVersion {
    [version] '7.6'
}

# Asks pwsh itself: in Windows PowerShell 5.1, $PSVersionTable describes 5.1, not the pwsh the kit's scripts run in.
function Test-PwshVersion {
    param([Parameter(Mandatory)] [version] $Minimum)
    if (-not (Test-CommandAvailable -Name 'pwsh')) {
        return $false
    }
    $result = Invoke-Native -FilePath 'pwsh' -Arguments '-NoProfile', '-Command', '$PSVersionTable.PSVersion.ToString()'
    # Invoke-Native merges stderr into the output, in no set order, so take the line that reads as a version.
    # A preview reads "7.7.0-preview.3"; its major and minor are enough to compare.
    $version = "$($result.Output | Where-Object { $_ -match '^\s*\d+\.\d+' } | Select-Object -Last 1)"
    if ($result.ExitCode -ne 0 -or $version -notmatch '^\s*(\d+)\.(\d+)') {
        return $false
    }
    [version] "$($Matches[1]).$($Matches[2])" -ge $Minimum
}

# Asks PowerShell 7 itself: Windows PowerShell 5.1 reads a different module folder, and the kit's scripts run in 7.
function Test-PwshModule {
    param(
        [Parameter(Mandatory)] [string] $Name,
        [Parameter(Mandatory)] [string] $MinimumVersion
    )
    if (-not (Test-CommandAvailable -Name 'pwsh')) {
        return $false
    }
    $moduleQuery = "if (Get-Module -ListAvailable -Name $Name | Where-Object Version -GE ([version] '$MinimumVersion')) { exit 0 } else { exit 1 }"
    (Invoke-Native -FilePath 'pwsh' -Arguments '-NoProfile', '-Command', $moduleQuery).ExitCode -eq 0
}

# The script PowerShell 7 runs to find Pester's files that aren't validly signed: one "<version>`t<file>`t<status>"
# line each. It checks every installed Pester 6 or later (the kit's minimum; Windows PowerShell's own Pester 3.4 is
# left alone), and every file of a type Authenticode signs, by extension rather than by "has a signature": an
# overwritten script has none, and reads NotSigned. Pester 6.2.0 has seven such files.
function Get-PesterSignatureProbe {
    @'
$signable = '.ps1', '.psm1', '.psd1', '.ps1xml', '.dll', '.cat'
foreach ($module in @(Get-Module -ListAvailable -Name Pester | Where-Object { $_.Version -ge [version] '6.0.0' })) {
    foreach ($file in @(Get-ChildItem -LiteralPath $module.ModuleBase -Recurse -File | Where-Object { $_.Extension -in $signable })) {
        $status = (Get-AuthenticodeSignature -LiteralPath $file.FullName).Status
        if ($status -ne 'Valid') {
            "$($module.Version)`t$($file.FullName.Substring($module.ModuleBase.Length + 1))`t$status"
        }
    }
}
'@
}

# Asks PowerShell 7 which of Pester's signed files aren't validly signed any more (ADR-0092): twice an agent's
# "restore" of a script, through a path variable a test run in a shared session had changed, overwrote one. Each
# problem has the Pester version it's in (none when the probe itself failed) and its text. A probe that fails is a problem too: it proves nothing. The check skips itself where this can't run
# (Get-PesterSignatureSkipReason).
function Get-PesterSignatureProblem {
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes((Get-PesterSignatureProbe)))
    $result = Invoke-Native -FilePath 'pwsh' -Arguments '-NoProfile', '-NonInteractive', '-EncodedCommand', $encoded
    if ($result.ExitCode -ne 0) {
        return [pscustomobject]@{ Version = $null; Text = "exit code $($result.ExitCode): $($result.Output -join ' ')" }
    }
    foreach ($line in $result.Output) {
        $parts = @($line -split "`t")
        if ($parts.Count -eq 3) {
            [pscustomobject]@{ Version = $parts[0]; Text = "Pester $($parts[0]): $($parts[1]) is $($parts[2])" }
        }
    }
}

function Get-PwshModuleInstallCommand {
    param(
        [Parameter(Mandatory)] [string] $Name,
        [Parameter(Mandatory)] [string] $Version,
        [switch] $Reinstall
    )
    $reinstallFlag = ''
    if ($Reinstall) {
        $reinstallFlag = ' -Reinstall'
    }
    "pwsh -NoProfile -Command `"Install-PSResource -Name $Name -Version $Version -Scope CurrentUser -Repository PSGallery -TrustRepository$reinstallFlag`""
}

# What the owner reads when the Pester signature check fails. When its files changed: each file, then the command
# that reinstalls each Pester they're in. When the probe itself failed (a problem with no version), that says
# nothing about Pester's files, so it only says the check couldn't run, and why.
function Format-PesterSignatureProblem {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [object[]] $Problem)
    $changed = @($Problem | Where-Object { $_.Version })
    if (-not $changed) {
        return "The check couldn't run, so Pester's files aren't confirmed: $(@($Problem | ForEach-Object { $_.Text }) -join '; ')."
    }
    $reinstalls = @($changed | ForEach-Object { $_.Version } | Sort-Object -Unique |
            ForEach-Object { Get-PwshModuleInstallCommand -Name 'Pester' -Version $_ -Reinstall })
    "Pester's own files have changed, so its runs can't be trusted: reinstall it yourself (installing is your step). " +
    "Not validly signed: $(@($changed | ForEach-Object { $_.Text }) -join '; '). Reinstall: $($reinstalls -join '; ')"
}

# Windows PowerShell 5.1 has no $IsWindows, and strict mode makes reading it an error there.
function Test-WindowsPlatform {
    [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
}

# Why the Pester signature check can't run here, or nothing when it can.
function Get-PesterSignatureSkipReason {
    if (-not (Test-WindowsPlatform)) {
        return 'Skipped: Get-AuthenticodeSignature is available only on Windows.'
    }
    if (-not (Test-CommandAvailable -Name 'pwsh')) {
        return 'Skipped: the check runs in PowerShell 7, which is missing.'
    }
}

function Test-VsCodeExtension {
    param([Parameter(Mandatory)] [string] $Id)
    (Test-CommandAvailable -Name 'code') -and (Invoke-Native -FilePath 'code' -Arguments '--list-extensions').Output -contains $Id
}

# The commit-msg hook (.githooks/, ADR-0027) runs only when this clone's core.hooksPath points at it.
function Test-GitHooksPath {
    param([Parameter(Mandatory)] [string] $RepoRoot)
    if (-not (Test-CommandAvailable -Name 'git')) {
        return $false
    }
    $result = Invoke-Native -FilePath 'git' -Arguments '-C', $RepoRoot, 'config', '--get', 'core.hooksPath'
    $result.ExitCode -eq 0 -and ("$($result.Output)".Trim() -eq '.githooks')
}

function New-DevMachineCheck {
    param(
        [Parameter(Mandatory)] [string] $Name,
        [Parameter(Mandatory)] [bool] $Required,
        [Parameter(Mandatory)] [scriptblock] $Test,
        [string] $InstallCommand,
        [string] $ManualAction,
        # What a failed check adds to ManualAction, worked out only when the check fails.
        [scriptblock] $Detail,
        # Returns why the check can't run on this machine, or nothing when it can.
        [scriptblock] $Skip
    )
    [pscustomobject]@{
        Name           = $Name
        Required       = $Required
        Test           = $Test
        InstallCommand = $InstallCommand
        ManualAction   = $ManualAction
        Detail         = $Detail
        Skip           = $Skip
    }
}

# The toolchain, required tools first. Optional tools are needed later in the build (VS Code for scripts
# the owner runs himself, D11; Docker for Testcontainers).
function Get-DevMachineCheck {
    param([Parameter(Mandatory)] [string] $RepoRoot)

    $pin = Get-PinnedSdk -GlobalJsonPath (Join-Path -Path $RepoRoot -ChildPath 'global.json')
    $sdkVersion = [version] $pin.Version
    $sdkTest = [scriptblock]::Create("Test-DotNetSdk -Pinned '$sdkVersion' -RollForward '$($pin.RollForward)'")

    $pwshMinimum = Get-MinimumPwshVersion
    $pwshTest = [scriptblock]::Create("Test-PwshVersion -Minimum '$pwshMinimum'")
    # winget install upgrades an older pwsh too, unless told --no-upgrade.
    New-DevMachineCheck -Name "PowerShell $pwshMinimum+" -Required $true -Test $pwshTest `
        -InstallCommand 'winget install --id Microsoft.PowerShell --exact'
    New-DevMachineCheck -Name 'Pester 6' -Required $true -Test { Test-PwshModule -Name 'Pester' -MinimumVersion '6.0.0' } `
        -InstallCommand (Get-PwshModuleInstallCommand -Name 'Pester' -Version '6.2.0')
    New-DevMachineCheck -Name 'Pester files signed' -Required $true -Test { -not @(Get-PesterSignatureProblem) } `
        -Detail { Format-PesterSignatureProblem -Problem @(Get-PesterSignatureProblem) } -Skip { Get-PesterSignatureSkipReason }
    New-DevMachineCheck -Name 'powershell-yaml' -Required $true -Test { Test-PwshModule -Name 'powershell-yaml' -MinimumVersion '0.4.12' } `
        -InstallCommand (Get-PwshModuleInstallCommand -Name 'powershell-yaml' -Version '0.4.12')
    New-DevMachineCheck -Name 'Git' -Required $true -Test { Test-CommandAvailable -Name 'git' } `
        -InstallCommand 'winget install --id Git.Git --exact'
    New-DevMachineCheck -Name 'GitHub CLI' -Required $true -Test { Test-CommandAvailable -Name 'gh' } `
        -InstallCommand 'winget install --id GitHub.cli --exact'
    New-DevMachineCheck -Name 'GitHub CLI signed in' -Required $true -Test { Test-GitHubSignIn } `
        -ManualAction 'Sign in yourself: run `gh auth login` in a separate PowerShell window, then run this script again.'
    New-DevMachineCheck -Name ".NET SDK $sdkVersion" -Required $true -Test $sdkTest `
        -InstallCommand "winget install --id Microsoft.DotNet.SDK.$($sdkVersion.Major) --exact --version $sdkVersion"
    New-DevMachineCheck -Name 'Claude Code' -Required $true -Test { Test-CommandAvailable -Name 'claude' } `
        -InstallCommand 'irm https://claude.ai/install.ps1 | iex'
    $hookTest = [scriptblock]::Create("Test-GitHooksPath -RepoRoot '$($RepoRoot -replace "'", "''")'")
    New-DevMachineCheck -Name 'Git commit-msg hook' -Required $true -Test $hookTest `
        -InstallCommand "git -C '$($RepoRoot -replace "'", "''")' config core.hooksPath .githooks"
    New-DevMachineCheck -Name 'VS Code' -Required $false -Test { Test-CommandAvailable -Name 'code' } `
        -InstallCommand 'winget install --id Microsoft.VisualStudioCode --exact'
    New-DevMachineCheck -Name 'VS Code PowerShell extension' -Required $false -Test { Test-VsCodeExtension -Id 'ms-vscode.powershell' } `
        -InstallCommand 'code --install-extension ms-vscode.powershell'
    New-DevMachineCheck -Name 'Docker' -Required $false -Test { Test-CommandAvailable -Name 'docker' } `
        -InstallCommand 'winget install --id Docker.DockerDesktop --exact'
    # The sample's database tests start SQL Server in Docker (Testcontainers, GAP-025), so a local run needs the engine
    # running, not only installed; without it they're skipped there, and CI still runs them.
    New-DevMachineCheck -Name 'Docker running' -Required $false -Test { Test-DockerRunning } `
        -ManualAction 'Start Docker Desktop: the sample''s database tests run SQL Server in Docker, and skip without it.' `
        -Skip { if (-not (Test-CommandAvailable -Name 'docker')) { 'Docker isn''t installed (the Docker check above).' } }
}

function Invoke-DevMachineCheck {
    param([Parameter(Mandatory)] [pscustomobject] $Check)

    # ok: present. action: only the owner can fix it. missing: required now. later: needed in a later build step.
    # skipped: it can't run on this machine, which says nothing about the tool.
    $skipReason = $null
    if ($Check.Skip) {
        $skipReason = & $Check.Skip
    }
    if ($skipReason) {
        return [pscustomobject]@{
            Name           = $Check.Name
            Required       = $Check.Required
            Status         = 'skipped'
            InstallCommand = $Check.InstallCommand
            ManualAction   = "$skipReason"
        }
    }

    $status = 'later'
    if (& $Check.Test) {
        $status = 'ok'
    }
    elseif (-not $Check.InstallCommand) {
        $status = 'action'
    }
    elseif ($Check.Required) {
        $status = 'missing'
    }

    $manualAction = $Check.ManualAction
    if ($status -ne 'ok' -and $Check.Detail) {
        $manualAction = "$manualAction $(& $Check.Detail)".Trim()
    }

    [pscustomobject]@{
        Name           = $Check.Name
        Required       = $Check.Required
        Status         = $status
        InstallCommand = $Check.InstallCommand
        ManualAction   = $manualAction
    }
}

function Invoke-InstallCommand {
    param([Parameter(Mandatory)] [string] $Command)

    # Installers report failure by exit code, not by throwing. Reset it first, so a leftover code from an
    # earlier command can't fail an install that runs no native command (irm ... | iex).
    # Their output goes to the host, so callers get only what they return themselves.
    $global:LASTEXITCODE = 0
    Invoke-Expression -Command $Command | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "'$Command' failed with exit code $LASTEXITCODE."
    }
}

# Runs every check, prints the results and, with -Install, installs what's missing one tool at a time.
# Returns 0 when every required tool is ready, otherwise 1.
function Initialize-DevMachine {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [string] $RepoRoot,
        [switch] $Install
    )

    $labels = @{ ok = '[ok]     '; missing = '[missing]'; later = '[later]  '; action = '[action] '; skipped = '[skipped]' }
    $colors = @{ ok = 'Green'; missing = 'Red'; later = 'Yellow'; action = 'Red'; skipped = 'Yellow' }

    Write-Host "`nChecking the dotnet-agent-kit toolchain on $env:COMPUTERNAME..." -ForegroundColor Cyan
    $results = @(Get-DevMachineCheck -RepoRoot $RepoRoot | ForEach-Object { Invoke-DevMachineCheck -Check $_ })
    foreach ($result in $results) {
        $line = "  $($labels[$result.Status]) $($result.Name)"
        if ($result.Status -in 'missing', 'later') {
            $line += "  ->  $($result.InstallCommand)"
        }
        elseif ($result.Status -in 'action', 'skipped') {
            $line += "  ->  $($result.ManualAction)"
        }
        Write-Host $line -ForegroundColor $colors[$result.Status]
    }

    $notReady = @($results | Where-Object { $_.Required -and $_.Status -notin 'ok', 'skipped' })

    if ($Install) {
        $installable = @($results | Where-Object { $_.Status -in 'missing', 'later' })
        foreach ($result in $installable) {
            if ($PSCmdlet.ShouldProcess($result.Name, $result.InstallCommand)) {
                Write-Host "`nInstalling $($result.Name): $($result.InstallCommand)" -ForegroundColor Cyan
                try {
                    Invoke-InstallCommand -Command $result.InstallCommand
                }
                catch {
                    # Typically a tool installed earlier in this run that isn't on PATH until a new window.
                    Write-Host "  $($result.Name) install failed: $($_.Exception.Message)" -ForegroundColor Red
                }
            }
        }
        if ($installable) {
            Write-Host "`nOpen a new PowerShell window so new tools are on PATH, then run this script again to confirm." -ForegroundColor Yellow
        }
    }
    elseif ($notReady) {
        Write-Host "`nFix the items above, or run again with -Install to install the missing tools." -ForegroundColor Red
    }
    else {
        Write-Host "`nAll required tools are ready." -ForegroundColor Green
    }

    if ($notReady) { 1 } else { 0 }
}

# Run when invoked as a script; stay quiet when dot-sourced (the tests do that).
if ($MyInvocation.InvocationName -ne '.') {
    exit (Initialize-DevMachine -RepoRoot $RepoRoot -Install:$Install)
}
