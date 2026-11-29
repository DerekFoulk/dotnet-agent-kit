#Requires -Version 7.6
<#
.SYNOPSIS
    The command guard (ADR-0077): Claude Code's PreToolUse hook for the Bash and PowerShell tools.

.DESCRIPTION
    Claude Code runs this before each Bash or PowerShell call, with the call as JSON on stdin (its hooks page). It
    resolves the command the way the shell will (PowerShell's own parser; a POSIX tokenizer for Bash) and applies the
    ask rules of .claude/settings.json, .claude/settings.local.json, the user's and the managed settings to what it
    resolved, so a quoted spelling, joined
    short options, a wrapper or another spelling of a path still prompts. It also asks when an argument is built only
    as the command runs (ADR-0077 says when). When it asks, it prints the decision as JSON; otherwise it prints
    nothing and the call goes through Claude Code's own rules. It reads the project from CLAUDE_PROJECT_DIR, or the
    input's cwd. It exits 0 either way: a failure inside the guard asks, and only a guard that can't start leaves the
    call to the rules alone.

.EXAMPLE
    '{"tool_name":"Bash","tool_input":{"command":"git push --for''ce''"}}' | pwsh -NoProfile -File ./tools/Invoke-CommandGuard.ps1
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module -Name (Join-Path $PSScriptRoot 'KitCommandGuard.psm1') -Force

# Read as UTF-8 whatever the console's code page; the decision is written in ASCII.
$reader = [IO.StreamReader]::new([Console]::OpenStandardInput(), [Text.UTF8Encoding]::new($false))
$hookInput = $reader.ReadToEnd()
# The user's settings folder, which Claude Code reads from CLAUDE_CONFIG_DIR when it's set, and the managed settings
# folder for this system (Claude Code's managed settings page).
$userSettingsDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$managedSettingsDir = if ($IsWindows) { Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'ClaudeCode' } elseif ($IsMacOS) { '/Library/Application Support/ClaudeCode' } else { '/etc/claude-code' }
$decision = Invoke-CommandGuard -InputJson $hookInput -ProjectDir ([string] $env:CLAUDE_PROJECT_DIR) -UserSettingsDir $userSettingsDir -ManagedSettingsDir $managedSettingsDir
if ($decision) { [Console]::Out.Write($decision) }
exit 0
