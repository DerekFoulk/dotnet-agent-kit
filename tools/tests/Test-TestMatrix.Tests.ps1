#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

# Test-TestMatrix.ps1 reports a production project in the solution that lacks the test projects TST-003's test matrix
# requires (GAP-027, ADR-0099).

Describe 'Test-TestMatrix.ps1' {
    BeforeAll {
        . (Join-Path $PSScriptRoot '..' 'Test-TestMatrix.ps1')

        # A solution in its own folder, with one project per entry in $Projects: a name and the files under it, each
        # file a relative path and its text. A project's file is the SDK project, or the entry's 'csproj' text.
        function New-Solution([hashtable] $Projects) {
            $folder = Join-Path $TestDrive "sln-$(New-Guid)"
            $entries = foreach ($name in $Projects.Keys) {
                $projectFolder = Join-Path $folder 'src' $name
                New-Item -ItemType Directory -Force -Path $projectFolder | Out-Null
                $files = $Projects[$name]
                $extension = if ($files.ContainsKey('extension')) { $files['extension'] } else { '.csproj' }
                $text = if ($files.ContainsKey('csproj')) { $files['csproj'] } else { '<Project Sdk="Microsoft.NET.Sdk" />' }
                Set-Content -LiteralPath (Join-Path $projectFolder "$name$extension") -Value $text
                foreach ($file in $files.Keys | Where-Object { $_ -notin 'csproj', 'extension' }) {
                    $path = Join-Path $projectFolder $file
                    New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
                    Set-Content -LiteralPath $path -Value $files[$file]
                }
                "<Project Path=""src/$name/$name$extension"" />"
            }
            $solution = Join-Path $folder 'App.slnx'
            "<Solution><Folder Name=""/src/"">$($entries -join '')</Folder></Solution>" | Set-Content -LiteralPath $solution
            $solution
        }

        # The messages of the problems the check finds in a solution of these projects, always as an array.
        function Get-Message([hashtable] $Projects) {
            , @(Get-TestMatrixProblem -Solution (New-Solution $Projects) | ForEach-Object Message)
        }

        # Every layered app needs its Architecture.Tests; the tests of one part add it, so only that part's needs show.
        $script:Architecture = @{ 'App.Architecture.Tests' = @{} }
    }

    It 'reports a Domain project without its unit test project' {
        $messages = Get-Message (@{ 'App.Domain' = @{ 'Rule.cs' = 'class Rule { }' } } + $script:Architecture)

        $messages | Should -HaveCount 1
        $messages[0] | Should -BeLike '*App.Domain*App.Domain.Tests*'
    }
}
