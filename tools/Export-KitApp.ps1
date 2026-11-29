#Requires -Version 7.6
<#
.SYNOPSIS
    Writes a new app repo's files, taken from the kit at one commit, into an empty folder (PR D2a, ADR-0032).

.DESCRIPTION
    The app gets the kit's build files, agent files, rules and checking scripts exactly as they are at the
    chosen commit, so an app pinned to a kit version has that version's files. Two exceptions:
    Directory.Packages.props leaves out the sample app's packages, and .claude/settings.json leaves out the
    allow and ask rules for kit scripts the app doesn't get (./tools/New-KitApp), since they could never fire
    there. The files come from a clean checkout of the commit (a temporary git worktree), never from the kit's
    working tree, so an unfinished local edit can't slip into an app.

    New-KitApp (PR D2b) calls this, then creates the GitHub repo. It passes -AppProfile, the intake's
    docs/app-profile.md, which is written before the agent rule files are generated, so the app's first rule files
    hold only the core ruleset and its app types' rulesets (ADR-0084).

.EXAMPLE
    ./tools/Export-KitApp.ps1 -Name Contoso.Orders -Destination ../Contoso.Orders -KitRef v0.1.0
#>
[CmdletBinding()]
param(
    [string] $Name,
    [string] $Destination,
    [string] $KitRef,
    [string] $KitRoot,
    [string] $AppProfile,
    [string] $AssertionsPackage
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Kit files an app gets unchanged. A trailing slash means every file under that folder.
$script:KitCopies = @(
    '.editorconfig', '.gitattributes', '.gitignore', 'global.json', 'nuget.config', 'Directory.Build.props',
    '.globalconfig', 'CodeMetricsConfig.txt', 'BannedSymbols.txt', 'BannedSymbols.Pure.txt',
    'CLAUDE.md', '.mcp.json', '.vscode/mcp.json', '.vscode/settings.json',
    '.claude/agents/reviewer.md', '.claude/skills/', 'docs/standards/', '.githooks/',
    '.github/pull_request_template.md', 'docs/adr/0000-template.md', 'docs/database-guide.md', 'docs/code-review.md',
    # The kit's release policy, which every app releases by (ADR-0096).
    'release-please-config.json'
)

# Kit skills an app doesn't get, though it gets the rest of .claude/skills/: new-app runs New-KitApp, which only the
# kit has (ADR-0058); discover-guidance, source-a-rule and recheck-sources work on the kit's own standards, which an
# app gets from the kit (ADR-0082, ADR-0083).
$script:KitOnlySkills = @('.claude/skills/new-app/', '.claude/skills/discover-guidance/', '.claude/skills/source-a-rule/',
    '.claude/skills/recheck-sources/')

# Kit files an app gets at another path.
$script:KitMoves = [ordered]@{
    # The test-project settings the kit's sample uses (xUnit v3, coverage); an app's tests live in tests/.
    'sample/Directory.Build.props' = 'tests/Directory.Build.props'
    # The sample's ServiceDefaults project, the template an app makes its own src/<Name>.ServiceDefaults from (ADR-0037):
    # the sync keeps the template current, and the project made from it is the app's.
    'sample/src/Bookmarks.ServiceDefaults/Bookmarks.ServiceDefaults.csproj' = '.kit/templates/ServiceDefaults/ServiceDefaults.csproj'
    'sample/src/Bookmarks.ServiceDefaults/ServiceDefaultsExtensions.cs' = '.kit/templates/ServiceDefaults/ServiceDefaultsExtensions.cs'
}

# The checking scripts an app's agents and hook run locally, kept under .kit/tools.
$script:KitTools = @(
    'Test-ConventionalTitle.ps1', 'Test-RedGreenOrder.ps1', 'Test-AdrSections.ps1', 'Test-CoverageGate.ps1',
    'Test-DeprecatedPackages.ps1', 'KitReview.psm1', 'Initialize-DevMachine.ps1', 'Build-AgentRules.ps1',
    'KitFrontMatter.psm1', 'Set-AgentMode.ps1', 'Test-Runbook.ps1', 'Test-ArchitectureDiagram.ps1',
    'Test-EmptyProjects.ps1', 'Test-TestMatrix.ps1', 'Test-SafeMigrations.ps1', 'Get-UiProject.ps1', 'KitSolution.psm1',
    'Test-BenchmarkBudget.ps1', 'Test-LoadBudget.ps1', 'Test-CodeShape.ps1', 'Test-Duplication.ps1',
    'Test-PackageLicenses.ps1', 'package-licenses.json', 'KitRuleStrength.psm1', 'rule-strength.json', 'Invoke-CommandGuard.ps1',
    'KitCommandGuard.psm1'
)

# Kit tool source an app builds on its own machine, kept under .kit at its kit path: Kit.CodeShape, which the code
# shape and duplicate code checks build and run (GAP-022), without its tests; and the kit's shared tests, which the
# app's tests/Directory.Build.props compiles into its test projects (GAP-037).
$script:KitToolSources = @('tools/CodeShape/src/', 'tools/AppTests/')

# The kit's build files, copied again into .kit, so the tools above build there with the kit's settings, as they do from
# the kit's download in CI: MSBuild takes the Directory.Build.props and Directory.Packages.props nearest a project, so a
# project under .kit finds these before the app's own. Directory.Packages.props whole, since the app's copy leaves out
# the kit tools' packages. Directory.Build.props too, with the two files it points to in every project, though the app's
# root has the same three: an app may add its own lines to its root copy (ADR-0044), and those mustn't reach the kit's
# tool. BannedSymbols.Pure.txt stays out: Directory.Build.props adds it only to a project marked pure (ADR-0080), and
# the kit's tools aren't.
$script:KitBuildRoot = @('Directory.Build.props', 'Directory.Packages.props', 'CodeMetricsConfig.txt', 'BannedSymbols.txt')

# Templates the app owns from the start: the sync job never changes them. The app fills in its runbook (OPS-004) and
# its architecture diagram (ARC-013), and
# names its load test in performance.yml (ADR-0062); Dependabot still moves that file's kit pin. release-please writes
# each release's version to .release-please-manifest.json (ADR-0096).
$script:AppOwnedTemplates = @('README.md', 'App.slnx', 'docs/corrections-log.md', 'docs/runbook.md', 'docs/architecture/modules.md',
    '.github/dependabot.yml',
    '.github/workflows/performance.yml', '.release-please-manifest.json')

# Where the app's own Build-AgentRules writes the rule files it generates from the kit's standards. The kit
# manages them, but they're rebuilt, never edited, so the sync job never merges them.
$script:GeneratedFolders = @('.claude/rules', '.github/instructions')

# The kit's block in such a file, from kit:begin to kit:end inclusive: the manifest hashes this text alone, and
# the sync job replaces only it.
$script:KitBlockPattern = '(?s)<!-- kit:begin.*?<!-- kit:end -->'

# Templates the app owns except for the block between kit:begin and kit:end, which is the kit's.
$script:KitBlockTemplates = @('AGENTS.md', 'THIRD-PARTY-NOTICES.md')

# Whether a kit file stays in the kit, inside a folder the app otherwise gets.
function Test-KitOnlyPath {
    param([Parameter(Mandatory)] [string] $Path)

    [bool] @($script:KitOnlySkills | Where-Object { $Path.StartsWith($_, [StringComparison]::Ordinal) })
}

# Lists what goes where: Source is a path in the kit, Target a path in the app. Owner says who changes
# the file later: Kit (the sync job replaces it), KitBlock (only the kit:begin..kit:end block is the
# kit's) or App.
function Get-KitAppFileMap {
    param(
        [Parameter(Mandatory)] [string] $KitRoot,
        [Parameter(Mandatory)] [string] $Commit,
        [Parameter(Mandatory)] [string] $Name
    )

    $folders = @($script:KitCopies | Where-Object { $_.EndsWith('/') })
    $inFolders = @(git -C $KitRoot ls-tree -r --name-only $Commit -- @($folders | ForEach-Object { $_.TrimEnd('/') }))
    if ($LASTEXITCODE -ne 0) { throw "git ls-tree failed for $Commit in $KitRoot." }

    foreach ($path in $script:KitCopies) {
        if ($path.EndsWith('/')) {
            foreach ($file in $inFolders | Where-Object { $_.StartsWith($path) -and -not (Test-KitOnlyPath -Path $_) }) {
                [pscustomobject]@{ Kind = 'Copy'; Owner = 'Kit'; Source = $file; Target = $file }
            }
        }
        else {
            [pscustomobject]@{ Kind = 'Copy'; Owner = 'Kit'; Source = $path; Target = $path }
        }
    }
    foreach ($source in $script:KitMoves.Keys) {
        [pscustomobject]@{ Kind = 'Copy'; Owner = 'Kit'; Source = $source; Target = $script:KitMoves[$source] }
    }
    foreach ($tool in $script:KitTools) {
        [pscustomobject]@{ Kind = 'Copy'; Owner = 'Kit'; Source = "tools/$tool"; Target = ".kit/tools/$tool" }
    }
    $sources = @(git -C $KitRoot ls-tree -r --name-only $Commit -- @($script:KitToolSources | ForEach-Object { $_.TrimEnd('/') }))
    if ($LASTEXITCODE -ne 0) { throw "git ls-tree failed for $Commit in $KitRoot." }
    foreach ($file in $sources + $script:KitBuildRoot) {
        [pscustomobject]@{ Kind = 'Copy'; Owner = 'Kit'; Source = $file; Target = ".kit/$file" }
    }

    # Claude Code's permission rules, without those for kit scripts the app doesn't get.
    [pscustomobject]@{ Kind = 'Settings'; Owner = 'Kit'; Source = '.claude/settings.json'; Target = '.claude/settings.json' }

    # Central package versions: the kit's build and test toolset, without its sample app's packages. The
    # app adds its own packages, so the app owns the file.
    [pscustomobject]@{ Kind = 'Packages'; Owner = 'App'; Source = 'Directory.Packages.props'; Target = 'Directory.Packages.props' }

    # The Playwright image the shared CI runs the app's browser tests in (GAP-033): its version follows the app's
    # Microsoft.Playwright, above, so the app starts with the kit's pin and owns it; its Dependabot moves it.
    [pscustomobject]@{ Kind = 'Copy'; Owner = 'App'; Source = '.config/playwright/Dockerfile'; Target = '.config/playwright/Dockerfile' }

    # The app's own files, rendered from templates/app. App.slnx takes the app's name.
    $templates = @(git -C $KitRoot ls-tree -r --name-only $Commit -- templates/app)
    if ($LASTEXITCODE -ne 0) { throw "git ls-tree failed for templates/app at $Commit." }
    foreach ($file in $templates) {
        $relative = $file.Substring('templates/app/'.Length)
        $owner = if ($relative -in $script:KitBlockTemplates) { 'KitBlock' } elseif ($relative -in $script:AppOwnedTemplates) { 'App' } else { 'Kit' }
        $target = if ($relative -eq 'App.slnx') { "$Name.slnx" } else { $relative }
        [pscustomobject]@{ Kind = 'Template'; Owner = $owner; Source = $file; Target = $target }
    }
}

# The kit AGENTS.md sections every repo shares, from "Whose rules win" up to the kit's own Commands.
function Get-KitAgentsSection {
    param([Parameter(Mandatory)] [string] $AgentsText)

    $match = [regex]::Match($AgentsText, '(?ms)^## Whose rules win\r?\n.*?(?=^## Commands\r?$)')
    if (-not $match.Success) { throw "The kit's AGENTS.md has no sections from '## Whose rules win' to '## Commands'." }
    $match.Value.TrimEnd()
}

# SHA-256 of text with LF line endings. git stores text as LF, but a checkout may give CRLF (core.autocrlf,
# .gitattributes eol=crlf), so hashing the LF form gives the same value on every machine and checkout.
function Get-KitTextHash {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Text)

    $lf = $Text -replace "`r`n", "`n"
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($lf))).ToLowerInvariant()
}

# .kit/manifest.json: the kit version an app was made from and every file the kit manages in it, with
# its SHA-256 (of the text with LF line endings), so the sync job (PR D3) knows what it may replace and
# can tell when someone edited one.
function Write-KitManifest {
    param(
        [Parameter(Mandatory)] [string] $Destination,
        [Parameter(Mandatory)] [object[]] $Map,
        [Parameter(Mandatory)] [string] $Commit,
        [Parameter(Mandatory)] [string] $KitVersion,
        [Parameter(Mandatory)] [string] $Name
    )

    $files = foreach ($entry in $Map | Where-Object { $_.Owner -ne 'App' } | Sort-Object Target) {
        $path = Join-Path $Destination $entry.Target
        if ($entry.Owner -eq 'KitBlock') {
            $block = [regex]::Match([IO.File]::ReadAllText($path), $script:KitBlockPattern)
            if (-not $block.Success) { throw "$($entry.Target) has no kit:begin..kit:end block." }
            [ordered]@{ path = $entry.Target; block = 'kit'; sha256 = (Get-KitTextHash -Text $block.Value) }
        }
        else {
            [ordered]@{ path = $entry.Target; sha256 = (Get-KitTextHash -Text ([IO.File]::ReadAllText($path))) }
        }
    }
    $manifest = [ordered]@{
        kitRepository = 'DerekFoulk/dotnet-agent-kit'
        kitVersion    = $KitVersion
        kitCommit     = $Commit
        # The sync job exports the app again at each kit version, under the same name (ADR-0044).
        appName       = $Name
        files         = @($files)
    }
    $json = ($manifest | ConvertTo-Json -Depth 4) -replace "`r`n", "`n"
    New-Item -ItemType Directory -Force -Path (Join-Path $Destination '.kit') | Out-Null
    [IO.File]::WriteAllText((Join-Path $Destination '.kit/manifest.json'), "$json`n", [Text.UTF8Encoding]::new($false))
}

# Whether a permission rule names a kit script in the repo's own tools folder that the app doesn't get, such as
# "./tools/New-KitApp*": the app has no such script, in tools/ or .kit/tools, so the rule only adds noise. A
# rule for a script the app does get (a KitTools entry) is kept, even under tools/: keeping errs safe. Only
# the root tools folder counts ("./tools/", ".\tools\" or a bare "tools/" starting an argument), in any case; a
# tools folder deeper in a path is the app's own. The path counts after a space, "(" or quote; one after any
# other character (as in "-File=./tools/x.ps1") isn't recognised, and its rule is kept. A script is named by a
# word character, then a name ending in ".ps1", ".psm1" or a "*" glob: so "./tools/../x" (leaving the folder),
# "./tools/tests/*" (a folder) and "tools/Generated" (no script) name none, and their rules are kept.
function Test-KitOnlyRule {
    param([Parameter(Mandatory)] [string] $Rule, [Parameter(Mandatory)] [string[]] $AppTools)

    $pattern = '(?i)[\s(''"](?:\.[/\\])?tools[/\\](?<name>\w[\w.-]*?)(?:\*|(?<extension>\.psm?1)(?![\w.-]))'
    foreach ($match in [regex]::Matches($Rule, $pattern)) {
        $named = $match.Groups['name'].Value + $match.Groups['extension'].Value
        if (-not ($AppTools | Where-Object { $_.StartsWith($named, [StringComparison]::OrdinalIgnoreCase) })) { return $true }
    }
    $false
}

# Points each command hook that runs a kit script, "${CLAUDE_PROJECT_DIR}/tools/<script>" in its command or args, at
# the app's copy in .kit/tools, where Get-KitAppFileMap puts the kit's tools (ADR-0077). Throws for a script the app
# doesn't get, since the hook would then fail on every call. Settings of another shape are left as they are.
function Update-KitAppHookPath {
    param([Parameter(Mandatory)] [Collections.IDictionary] $Settings, [Parameter(Mandatory)] [string[]] $AppTools)

    if ($Settings['hooks'] -isnot [Collections.IDictionary]) { return }
    $pattern = '\$\{CLAUDE_PROJECT_DIR\}/tools/(?<name>[\w.-]+)'
    $rewrite = {
        param([string] $Text)
        [regex]::Replace($Text, $pattern, {
                param($match)
                $name = $match.Groups['name'].Value
                if ($name -notin $AppTools) { throw "A hook in the kit's .claude/settings.json runs tools/$name, which an app doesn't get." }
                '${CLAUDE_PROJECT_DIR}/.kit/tools/' + $name
            })
    }
    foreach ($groups in @($Settings['hooks'].Values | Where-Object { $_ -is [Collections.IList] })) {
        foreach ($group in @($groups | Where-Object { $_ -is [Collections.IDictionary] -and $_['hooks'] -is [Collections.IList] })) {
            foreach ($hook in @($group['hooks'] | Where-Object { $_ -is [Collections.IDictionary] })) {
                if ($hook['command'] -is [string]) { $hook['command'] = & $rewrite $hook['command'] }
                if ($hook['args'] -is [Collections.IList]) { $hook['args'] = @($hook['args'] | ForEach-Object { if ($_ -is [string]) { & $rewrite $_ } else { $_ } }) }
            }
        }
    }
}

# The kit's .claude/settings.json for an app: every setting as it is, except the allow and ask rules that are
# kit-only. Worked out from the tools an app gets, so a rule for a new kit-only script is dropped without being
# listed anywhere. Deny rules are never dropped: they only ever protect.
function Get-KitAppSettingsText {
    param([Parameter(Mandatory)] [string] $SettingsText, [Parameter(Mandatory)] [string[]] $AppTools)

    # -DateKind String: otherwise ISO dates become DateTime and are written back in this machine's time zone.
    $settings = $SettingsText | ConvertFrom-Json -AsHashtable -DateKind String
    if ($settings -isnot [Collections.IDictionary] -or $settings['permissions'] -isnot [Collections.IDictionary]) {
        throw "The kit's .claude/settings.json has no ""permissions"" object."
    }
    foreach ($list in 'allow', 'ask') {
        if ($settings['permissions'].Contains($list)) {
            $rules = $settings['permissions'][$list]
            if ($rules -isnot [Collections.IList] -or @($rules | Where-Object { $_ -isnot [string] -or $_ -eq '' }).Count) {
                throw "In the kit's .claude/settings.json, ""permissions.$list"" isn't a list of rules."
            }
            $settings['permissions'][$list] = @($settings['permissions'][$list] | Where-Object { -not (Test-KitOnlyRule -Rule $_ -AppTools $AppTools) })
        }
    }
    Update-KitAppHookPath -Settings $settings -AppTools $AppTools
    # 100 is ConvertTo-Json's maximum. Anything deeper would be written as a type name with only a warning, so the
    # warning stops the export instead.
    $json = $settings | ConvertTo-Json -Depth 100 -WarningAction SilentlyContinue -WarningVariable truncated
    if ($truncated) {
        throw "In the kit's .claude/settings.json, a setting is nested deeper than 100 levels, more than ConvertTo-Json can write."
    }
    "$($json -replace "`r`n", "`n")`n"
}

# A labelled package group in Directory.Packages.props, with the comment line above it and one blank line after it, as
# a regex. New-FreshApp adds the "Sample app" group back for its web-api probe with the same pattern (ADR-0095).
function Get-KitPackageGroupPattern {
    param([Parameter(Mandatory)] [string] $Label)

    '(?ms)(^[ \t]*<!--[^\r\n]*-->\r?\n)?^[ \t]*<ItemGroup Label="{0}">.*?</ItemGroup>\r?\n(\r?\n)?' -f [regex]::Escape($Label)
}

# Drops the package groups that are only the kit's, each with the comment line above it, from Directory.Packages.props:
# "Sample app" (the kit's sample's packages) and "Kit tools" (its own checking tools', which build with the kit's own
# props: from the kit's download in CI, and from the copy in .kit on an app's machine (GAP-022), so the app's own
# projects never need them; transitive pinning would force them on its packages).
# Every kit commit has a "Sample app" group; one from before the kit tools had none of the other.
function Remove-KitSamplePackage {
    param([Parameter(Mandatory)] [string] $PropsText)

    $sample = Get-KitPackageGroupPattern -Label 'Sample app'
    if (-not [regex]::IsMatch($PropsText, $sample)) { throw "The kit's Directory.Packages.props has no ItemGroup labelled 'Sample app'." }
    $text = [regex]::Replace([regex]::Replace($PropsText, $sample, ''), (Get-KitPackageGroupPattern -Label 'Kit tools'), '')
    [xml] $text | Out-Null # still well-formed
    $text
}

# The app's assertions package (ADR-0004): its tests use the one its profile chose. The intake at the kit commit lists
# the assertions tools; the app keeps only the chosen one's version (CRF-004) and names it as KitAssertionsPackage, which
# tests/Directory.Build.props references and imports. Without a choice, it's tests/Directory.Build.props' own default.
function Set-KitAssertionsPackage {
    param(
        [Parameter(Mandatory)] [string] $PropsText,
        [Parameter(Mandatory)] [string] $Checkout,
        [string] $Package
    )

    $testProps = [IO.File]::ReadAllText((Join-Path $Checkout 'sample' 'Directory.Build.props'))
    $default = [regex]::Match($testProps, '<KitAssertionsPackage Condition="[^"]*">([^<]+)</KitAssertionsPackage>')
    if (-not $default.Success) {
        # A kit commit from before the choice, which the kit sync exports as an app's base version: its tests use
        # FluentAssertions whatever was chosen, so its props stay as they were.
        if ($Package) { throw "The kit at this commit has no KitAssertionsPackage in sample/Directory.Build.props, so its apps can't use '$Package'." }
        return $PropsText
    }
    $intake = [IO.File]::ReadAllText((Join-Path $Checkout 'templates' 'app-intake.json')) | ConvertFrom-Json -AsHashtable
    $unit = @($intake['testKinds'] | Where-Object { $_['id'] -ceq 'unit' })
    $offered = @($unit | ForEach-Object { $_['tools'] } | Where-Object { $_['role'] -ceq 'assertions' } | ForEach-Object { $_['package'] })
    if (-not $Package) { $Package = $default.Groups[1].Value }
    if ($Package -cnotin $offered) { throw "'$Package' isn't an assertions package the intake offers: $($offered -join ', ')." }

    $text = $PropsText
    foreach ($other in $offered | Where-Object { $_ -cne $Package }) {
        $text = [regex]::Replace($text, ('(?m)^[ \t]*<PackageVersion Include="{0}" [^>]*/>\r?\n' -f [regex]::Escape($other)), '')
    }
    $newline = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $property = @(
        '  <!-- The assertions package this app''s tests use, its profile''s choice (the kit''s ADR-0004): tests/Directory.Build.props'
        '       references and imports it. -->'
        '  <PropertyGroup>'
        "    <KitAssertionsPackage>$Package</KitAssertionsPackage>"
        '  </PropertyGroup>'
        ''
        ''
    ) -join $newline
    # After the central package management settings, the file's first property group.
    $after = [regex]::Match($text, '</PropertyGroup>\r?\n\r?\n')
    if (-not $after.Success) { throw "The kit's Directory.Packages.props has no property group to put KitAssertionsPackage after." }
    $text = $text.Insert($after.Index + $after.Length, $property)
    [xml] $text | Out-Null # still well-formed
    $text
}

# Runs the app's own copy of Build-AgentRules, so its .claude/rules, .github/instructions and
# copilot-instructions.md exist from the first commit and pass -Check. Returns the rule files as map
# entries: they come from the kit's standards, so the kit manages them. copilot-instructions.md copies the
# app's AGENTS.md, which the app edits, so it stays out of the manifest.
function New-KitAgentRuleFile {
    param([Parameter(Mandatory)] [string] $Destination)

    $builder = Join-Path $Destination '.kit/tools/Build-AgentRules.ps1'
    $output = & pwsh -NoProfile -File $builder -RepoRoot $Destination 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "Generating the app's agent rule files failed:`n$output" }

    foreach ($folder in $script:GeneratedFolders) {
        $directory = Join-Path $Destination $folder
        if (-not (Test-Path -LiteralPath $directory)) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $directory -File | Sort-Object Name) {
            $target = "$folder/$($file.Name)"
            [pscustomobject]@{ Kind = 'Generated'; Owner = 'Kit'; Source = $null; Target = $target }
        }
    }
}

# The release tag that points to the commit, or 'unreleased'. Only a tag counts: a ref that merely looks
# like a release (v0.1.0~3, a branch named v1.2.3-wip) would label the app with a release it isn't, and
# ADR-0031 trusts a pin only when a release tag points to it.
function Get-KitVersionLabel {
    param(
        [Parameter(Mandatory)] [string] $KitRoot,
        [Parameter(Mandatory)] [string] $KitRef,
        [Parameter(Mandatory)] [string] $Commit
    )

    # Release tags (vX.Y.Z) that point at the commit itself; prefer the one the caller named.
    $releases = @(git -C $KitRoot tag --points-at $Commit 2>$null | Where-Object { $_ -cmatch '^v\d+\.\d+\.\d+$' })
    if ($KitRef -cin $releases) { return $KitRef }
    if ($releases) { return ($releases | Sort-Object { [version] $_.Substring(1) } | Select-Object -Last 1) }
    'unreleased'
}

# Refuses a name that can't be an app's solution file, folder and root namespace.
function Assert-KitAppName {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Name)

    # A dotted .NET name (Contoso.Orders): it becomes the solution's file name and the root namespace.
    if ($Name -cnotmatch '^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9]*)*$') {
        throw "The app name '$Name' isn't a dotted .NET name such as Contoso.Orders: letters and digits, each part starting with a letter."
    }
    # Windows reserves device names such as Con and Nul. Current Windows 11 accepts Con.Orders.slnx, but a
    # bare Con folder fails, and older Windows and some tools refuse the name with an extension too.
    $device = @($Name.Split('.') | Where-Object { $_ -match '^(?i:con|prn|aux|nul|com[1-9]|lpt[1-9])$' })
    if ($device) {
        throw "The app name '$Name' contains '$($device[0])', a Windows device name, which Windows and some tools refuse as a file or folder name."
    }
}

function Export-KitApp {
    param(
        [Parameter(Mandatory)] [string] $Name,
        [Parameter(Mandatory)] [string] $Destination,
        [Parameter(Mandatory)] [string] $KitRef,
        [Parameter(Mandatory)] [string] $KitRoot,
        [string] $AppProfile,
        [string] $AssertionsPackage
    )

    # .NET file calls resolve a relative path against the process's directory, not PowerShell's location.
    $Destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
    $KitRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($KitRoot)

    Assert-KitAppName -Name $Name
    if ((Test-Path -LiteralPath $Destination) -and @(Get-ChildItem -LiteralPath $Destination -Force).Count -gt 0) {
        throw "$Destination isn't empty. Export into a new or empty folder, so no existing file is overwritten."
    }

    $commit = (git -C $KitRoot rev-parse --verify --quiet "$KitRef^{commit}" | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or -not $commit) { throw "'$KitRef' isn't a commit or tag in $KitRoot." }
    $KitVersion = Get-KitVersionLabel -KitRoot $KitRoot -KitRef $KitRef -Commit $commit

    $checkout = Join-Path ([IO.Path]::GetTempPath()) "kit-export-$([guid]::NewGuid().ToString('N'))"
    git -C $KitRoot worktree add --quiet --detach $checkout $commit
    if ($LASTEXITCODE -ne 0) { throw "Couldn't check out $commit from $KitRoot." }
    $created = $false
    try {
        $values = @{
            Name          = $Name
            KitCommit     = $commit
            KitVersion    = $KitVersion
            KitSections   = Get-KitAgentsSection -AgentsText ([IO.File]::ReadAllText((Join-Path $checkout 'AGENTS.md')))
            # The kit's notices without their title; the template has its own.
            KitNotices    = ([IO.File]::ReadAllText((Join-Path $checkout 'THIRD-PARTY-NOTICES.md')) -replace '(?s)^# [^\r\n]*\r?\n(\r?\n)?', '').TrimEnd()
        }

        $created = -not (Test-Path -LiteralPath $Destination)
        New-Item -ItemType Directory -Force -Path $Destination | Out-Null
        $map = @(Get-KitAppFileMap -KitRoot $KitRoot -Commit $commit -Name $Name)
        foreach ($entry in $map) {
            $source = Join-Path $checkout $entry.Source
            $target = Join-Path $Destination $entry.Target
            New-Item -ItemType Directory -Force -Path (Split-Path $target -Parent) | Out-Null
            if ($entry.Kind -eq 'Template') {
                $text = [regex]::Replace([IO.File]::ReadAllText($source), '\{\{([A-Za-z]+)\}\}', {
                        param($match)
                        $key = $match.Groups[1].Value
                        if (-not $values.ContainsKey($key)) { throw "Unknown placeholder {{$key}} in $($entry.Source)." }
                        $values[$key]
                    })
                [IO.File]::WriteAllText($target, $text, [Text.UTF8Encoding]::new($false))
            }
            elseif ($entry.Kind -eq 'Packages') {
                $props = Remove-KitSamplePackage -PropsText ([IO.File]::ReadAllText($source))
                $props = Set-KitAssertionsPackage -PropsText $props -Checkout $checkout -Package $AssertionsPackage
                [IO.File]::WriteAllText($target, $props, [Text.UTF8Encoding]::new($false))
            }
            elseif ($entry.Kind -eq 'Settings') {
                [IO.File]::WriteAllText($target, (Get-KitAppSettingsText -SettingsText ([IO.File]::ReadAllText($source)) -AppTools $script:KitTools), [Text.UTF8Encoding]::new($false))
            }
            else {
                Copy-Item -LiteralPath $source -Destination $target
            }
        }
        # App-owned, so not in the manifest; written first, because the app's Build-AgentRules reads its app types.
        if ($AppProfile) {
            New-Item -ItemType Directory -Force -Path (Join-Path $Destination 'docs') | Out-Null
            [IO.File]::WriteAllText((Join-Path $Destination 'docs' 'app-profile.md'), $AppProfile, [Text.UTF8Encoding]::new($false))
        }
        $map += @(New-KitAgentRuleFile -Destination $Destination)
        Write-KitManifest -Destination $Destination -Map $map -Commit $commit -KitVersion $KitVersion -Name $Name
    }
    catch {
        # A half-written app would block the rerun ("isn't empty"); remove only what this run made.
        if ($created -and (Test-Path -LiteralPath $Destination)) { Remove-Item -LiteralPath $Destination -Recurse -Force }
        elseif (Test-Path -LiteralPath $Destination) { Get-ChildItem -LiteralPath $Destination -Force | Remove-Item -Recurse -Force }
        throw
    }
    finally {
        git -C $KitRoot worktree remove --force $checkout
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    if (-not $KitRoot) { $KitRoot = Split-Path -Path $PSScriptRoot -Parent }
    try {
        Export-KitApp -Name $Name -Destination $Destination -KitRef $KitRef -KitRoot $KitRoot -AppProfile $AppProfile -AssertionsPackage $AssertionsPackage
    }
    catch {
        Write-Host $_.Exception.Message -ForegroundColor Red
        exit 1
    }
    exit 0
}
