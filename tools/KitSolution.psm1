#Requires -Version 7.6
# How the kit's scripts read a .NET solution (CRF-003): the projects a .slnx lists, the framework MSBuild must
# evaluate a multi-target project through, which projects are benchmarks, test-side or UI projects, and which files
# are a project's own. Every kit script and shared workflow that reads a solution comes here.

Set-StrictMode -Version Latest

# The projects a .slnx solution lists, in its order, inside solution folders too. Path is as the solution writes it;
# FullPath is the file's full path with this OS's separators. A listed project needn't exist: each caller decides
# what a missing one means.
function Get-SolutionProject {
    param([Parameter(Mandatory)] [string] $Solution)

    if (-not (Test-Path -LiteralPath $Solution -PathType Leaf)) { throw "No solution file at '$Solution'." }
    # The kit's solutions are .slnx: New-KitApp writes one, and every shared workflow takes one.
    $extension = [IO.Path]::GetExtension($Solution)
    if ($extension -ne '.slnx') {
        $convert = if ($extension -eq '.sln') { " Convert it with 'dotnet sln $Solution migrate'." } else { '' }
        throw "$Solution isn't a .slnx solution, the only kind the kit's scripts read.$convert"
    }
    # The file system's own path, not a PowerShell drive's (TestDrive:\, a mapped drive), which .NET can't read.
    $folder = Split-Path -Parent (Resolve-Path -LiteralPath $Solution).ProviderPath
    foreach ($node in ([xml] (Get-Content -LiteralPath $Solution -Raw)).SelectNodes('//Project')) {
        $path = $node.GetAttribute('Path')
        # A hand-written solution may use Windows separators. PowerShell's commands, Join-Path among them, accept \ or /
        # on every OS (about_Path_Syntax), so FullPath has this OS's own; the tests, which CI runs on Linux too, pin it.
        [pscustomobject]@{ Path = $path; FullPath = [IO.Path]::GetFullPath((Join-Path $folder $path)) }
    }
}

# The framework to evaluate a project through, from MSBuild's evaluated properties (-getProperty:TargetFramework
# -getProperty:TargetFrameworks): a multi-target project's first, or nothing for a project MSBuild already evaluated
# for one framework. MSBuild's outer evaluation of a multi-target project has no Compile items or output folder.
function Get-FirstTargetFramework {
    param([Parameter(Mandatory)] [object] $Properties)

    # MSBuild gives every property it was asked for, empty or not; a missing one means the caller didn't ask.
    foreach ($name in 'TargetFramework', 'TargetFrameworks') {
        if (-not $Properties.PSObject.Properties[$name]) {
            throw "MSBuild's evaluated properties have no $name; evaluate the project with -getProperty:$name."
        }
    }
    if (-not $Properties.TargetFramework) {
        $Properties.TargetFrameworks -split ';' | Where-Object { $_ } | Select-Object -First 1
    }
}

# Whether a project, by its name (its file name without the extension, also its assembly name unless the project sets
# AssemblyName; the coverage gate passes assembly names, the SBOM filter and the workflow file names), is a benchmarks
# project (ADR-0062): one whose name ends in ".Benchmarks", in that case. This is the one statement of that rule
# (CRF-003). The coverage gate, the SBOM's solution filter and performance.reusable.yml call it. MSBuild
# (sample/Directory.Build.props, an app's tests/Directory.Build.props) and .editorconfig can't, so KitSolution.Tests.ps1
# checks each of them against it.
function Test-BenchmarksProject {
    # An empty name (a Cobertura package or a solution entry with none) is no benchmarks project, as before the move.
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Name)

    # Case-sensitive, as MSBuild's String.EndsWith in tests/Directory.Build.props is.
    $Name -clike '*.Benchmarks'
}

# Whether a project, by its name, is test-side code: a test project (a name ending in "Tests") or a benchmarks
# project. Neither ships; they measure production code. The coverage gate leaves them out and the test matrix check
# judges every other project (TST-003, TST-004).
function Test-TestSideProject {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Name)

    $Name -like '*Tests' -or (Test-BenchmarksProject -Name $Name)
}

# The MSBuild property that makes a project a UI project (a MAUI or desktop project, ARC-010), its kind, and the
# GitHub runners that build it. Get-UiProject.ps1 lists them; the test matrix check leaves them out.
$script:UiKinds = @(
    [pscustomobject]@{ Property = 'UseMaui'; Kind = 'Maui'; Os = @('windows-latest', 'macos-latest') }
    [pscustomobject]@{ Property = 'UseWPF'; Kind = 'Wpf'; Os = @('windows-latest') }
    [pscustomobject]@{ Property = 'UseWindowsForms'; Kind = 'WindowsForms'; Os = @('windows-latest') }
    [pscustomobject]@{ Property = 'UseWinUI'; Kind = 'WinUI'; Os = @('windows-latest') }
)

# A project file's UI kind (Property, Kind, Os), or nothing for a project that isn't a UI project. It reads the file
# as written: a property set in Directory.Build.props, an import or through another property isn't seen (ADR-0059).
function Get-UiProjectKind {
    param([Parameter(Mandatory)] [xml] $Xml)

    $script:UiKinds | Where-Object {
        @($Xml.SelectNodes("//PropertyGroup/$($_.Property)") | ForEach-Object { $_.InnerText.Trim() }) -contains 'true'
    } | Select-Object -First 1
}

# Where the build writes output and generated C# by default (BaseOutputPath and BaseIntermediateOutputPath): not the
# project's own files.
$script:BuildFolders = 'bin', 'obj'

# The project's own files: under its folder, outside its bin/ and obj/, and outside any subfolder that holds a
# project of its own (a console tool's tests can sit beneath it). One scan, which doesn't follow links, then the
# folders to leave out are dropped by path: walking folder by folder was 34 times slower under a node_modules.
function Get-ProjectOwnFile {
    param([Parameter(Mandatory)] [string] $Folder)

    $Folder = [IO.Path]::GetFullPath($Folder).TrimEnd([IO.Path]::DirectorySeparatorChar)
    $all = @(Get-ChildItem -LiteralPath $Folder -Recurse -File)
    $excluded = @($script:BuildFolders | ForEach-Object { Join-Path $Folder $_ }) +
        @($all | Where-Object { $_.Extension -like '.*proj' -and $_.DirectoryName -ne $Folder } | ForEach-Object DirectoryName)
    $prefixes = @($excluded | Sort-Object -Unique | ForEach-Object { $_ + [IO.Path]::DirectorySeparatorChar })
    $all | Where-Object {
        $path = $_.FullName
        -not ($prefixes | Where-Object { $path.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) })
    }
}

Export-ModuleMember -Function Get-SolutionProject, Get-FirstTargetFramework, Test-BenchmarksProject, Test-TestSideProject,
    Get-UiProjectKind, Get-ProjectOwnFile
