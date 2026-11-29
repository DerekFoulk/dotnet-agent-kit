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

    # The brief's matrix: application code gets unit tests, and functional tests through the API.
    It 'reports an Application project without its unit test project and a FunctionalTests project' {
        $messages = Get-Message (@{ 'App.Application' = @{ 'Handler.cs' = 'class Handler { }' } } + $script:Architecture)

        $messages | Should -HaveCount 2
        $messages | Should -Contain 'App.Application has no unit test project: add App.Application.Tests (TST-003).'
        $messages | Should -Contain 'App.Application needs functional tests, and the solution has no *.FunctionalTests project: add one (TST-003).'
    }

    # Infrastructure talks to a database or another service, which only an integration test reaches for real.
    It 'reports an Infrastructure project when the solution has no IntegrationTests project' {
        $messages = Get-Message (@{ 'App.Infrastructure' = @{ 'Store.cs' = 'class Store { }' } } + $script:Architecture)

        $messages | Should -Be @('App.Infrastructure needs integration tests, and the solution has no *.IntegrationTests project: add one (TST-003).')
    }

    It 'passes an Infrastructure project with an IntegrationTests project, and needs no unit test project for it' {
        $messages = Get-Message (@{ 'App.Infrastructure' = @{ 'Store.cs' = 'class Store { }' }; 'App.IntegrationTests' = @{} } + $script:Architecture)

        $messages | Should -BeNullOrEmpty
    }

    # Endpoints (.Api, a module's .Presentation), the contract the snapshot and ContractTypeTests check, and the host
    # wiring the shared host checks test are all tested through the host, in FunctionalTests.
    It 'reports a <Ending> project when the solution has no FunctionalTests project, and needs no unit test project for it' -ForEach @(
        @{ Ending = 'Api' }
        @{ Ending = 'Presentation' }
        @{ Ending = 'Contracts' }
        @{ Ending = 'ServiceDefaults' }
    ) {
        $messages = Get-Message (@{ "App.$Ending" = @{ 'Endpoints.cs' = 'class Endpoints { }' } } + $script:Architecture)

        $messages | Should -Be @("App.$Ending needs functional tests, and the solution has no *.FunctionalTests project: add one (TST-003).")
    }

    # The shared architecture tests check the layers' directions, so a solution with layers needs the project they're
    # compiled into (ADR-0081).
    It 'reports a solution with a layered project and no Architecture.Tests project, once' {
        $messages = Get-Message @{ 'App.Domain' = @{ 'Rule.cs' = 'class Rule { }' }; 'App.Domain.Tests' = @{}; 'App.Web' = @{ 'Program.cs' = 'return;' } }

        $messages | Should -Be @('The solution has layered projects (App.Domain, App.Web) and no *.Architecture.Tests project: add one (TST-003).')
    }

    It 'needs no Architecture.Tests project in a solution without layers' {
        $messages = Get-Message @{ 'Tool' = @{ 'Program.cs' = 'return;' }; 'Tool.Tests' = @{} }

        $messages | Should -BeNullOrEmpty
    }

    # Every new app's solution starts with no projects, and CI runs the check on it (ADR-0032).
    It 'passes a solution with no projects' {
        $solution = Join-Path $TestDrive "empty-$(New-Guid).slnx"
        Set-Content -LiteralPath $solution -Value '<Solution />'

        @(Get-TestMatrixProblem -Solution $solution) | Should -BeNullOrEmpty
    }

    # A web UI is tested in a real browser, from the app's E2E.Tests (UI-002). Its components get bUnit tests only when
    # they hold logic of their own (docs/standards/testing.md), which a tool can't tell, so no unit project is required.
    It 'reports a web UI (its own <File>) when the solution has no E2E.Tests project, and needs no unit test project for it' -ForEach @(
        @{ File = 'Components/Pages/Home.razor' }
        @{ File = 'Pages/Index.cshtml' }
    ) {
        $messages = Get-Message @{ 'Site' = @{ $File = '<h1>Home</h1>'; 'Program.cs' = 'return;' } }

        $messages | Should -Be @('Site is a web UI and needs browser tests, and the solution has no *.E2E.Tests project: add one (TST-003).')
    }

    # Rows combine: a layer that is also a web UI needs both.
    It 'reports a Presentation project with Razor components for both its functional and its browser tests' {
        $messages = Get-Message (@{ 'App.Presentation' = @{ 'Orders.razor' = '<h1>Orders</h1>' } } + $script:Architecture)

        $messages | Should -HaveCount 2
        $messages | Should -Contain 'App.Presentation needs functional tests, and the solution has no *.FunctionalTests project: add one (TST-003).'
        $messages | Should -Contain 'App.Presentation is a web UI and needs browser tests, and the solution has no *.E2E.Tests project: add one (TST-003).'
    }

    It 'doesn''t count a Razor file in a nested project''s folder, or under obj/' {
        $messages = Get-Message @{ 'Tool' = @{
                'Program.cs' = 'return;'
                'Tool.Tests/Tool.Tests.csproj' = '<Project Sdk="Microsoft.NET.Sdk" />'
                'Tool.Tests/Page.razor' = '<h1>Not the tool''s</h1>'
                'obj/Generated.razor' = '<h1>Built</h1>'
            }
        }

        $messages | Should -Not -Match 'web UI'
    }

    # ARC-009: a console tool, a standalone worker or a library is one project and its tests.
    It 'reports a project of no part (a tool, a worker, a library) without its unit test project' {
        $messages = Get-Message @{ 'Tool' = @{ 'Program.cs' = 'return;' } }

        $messages | Should -Be @('Tool has no unit test project: add Tool.Tests (TST-003).')
    }

    # A .Web host whose components live in another project is a layer, tested through its host (GAP-052), not a part
    # of its own.
    It 'needs no unit test project for a .Web project without Razor files' {
        $messages = Get-Message (@{ 'App.Web' = @{ 'Program.cs' = 'return;' } } + $script:Architecture)

        $messages | Should -BeNullOrEmpty
    }

    # Review round 1: an Aspire AppHost only starts the app's hosts, which carry the tests; Aspire testing drives it
    # from a functional or E2E project (templates/app-intake.json), never from a unit project of its own.
    It 'needs no test project of its own for an Aspire AppHost' {
        $messages = Get-Message @{ 'Shop.AppHost' = @{ 'AppHost.cs' = 'return;'; 'csproj' = '<Project Sdk="Aspire.AppHost.Sdk/13.0.0" />' } }

        $messages | Should -BeNullOrEmpty
    }

    # The architecture tests compare endings with StringComparison.Ordinal, so a part is read as they read it.
    It 'reads a name''s ending with regard to case, as the architecture tests do' {
        $messages = Get-Message @{ 'App.infrastructure' = @{ 'Store.cs' = 'class Store { }' } }

        $messages | Should -Be @('App.infrastructure has no unit test project: add App.infrastructure.Tests (TST-003).')
    }

    It 'matches a test project''s name without regard to case, as Windows and MSBuild do' {
        $messages = Get-Message @{ 'Tool' = @{ 'Program.cs' = 'return;' }; 'tool.tests' = @{} }

        $messages | Should -BeNullOrEmpty
    }

    # No test project can load a UI project (ARC-010): its logic lives in libraries the matrix judges, and its UI tests
    # wait for a native UI test tool (GAP-032). Test and benchmarks projects measure production code.
    It 'judges no <What>' -ForEach @(
        @{ What = 'MAUI project'; Name = 'App.Mobile'; Files = @{ 'MauiProgram.cs' = 'class MauiProgram { }'; 'csproj' = '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><UseMaui>true</UseMaui></PropertyGroup></Project>' } }
        @{ What = 'WPF project'; Name = 'Desk'; Files = @{ 'App.xaml.cs' = 'class App { }'; 'csproj' = '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><UseWPF>true</UseWPF></PropertyGroup></Project>' } }
        @{ What = 'benchmarks project'; Name = 'App.Benchmarks'; Files = @{ 'Bench.cs' = 'class Bench { }' } }
        @{ What = 'test project'; Name = 'Other.Tests'; Files = @{ 'Tests.cs' = 'class Tests { }' } }
        @{ What = 'project that isn''t C#'; Name = 'App.Client'; Files = @{ 'extension' = '.esproj'; 'index.js' = '' } }
    ) {
        $messages = Get-Message @{ $Name = $Files }

        $messages | Should -BeNullOrEmpty
    }

    # CRF-003: the shared architecture tests' C# list is the source of which name endings are layers.
    It 'reads the same layer endings as the shared architecture tests' {
        $text = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..' 'AppTests' 'Architecture' 'DeclarationTests.cs')
        $declared = [regex]::Match($text, 's_layerEndings\s*=\s*\[(?<list>[^\]]*)\]').Groups['list'].Value

        $endings = @([regex]::Matches($declared, '"(?<ending>[^"]+)"') | ForEach-Object { $_.Groups['ending'].Value })

        $endings | Should -Not -BeNullOrEmpty
        $script:LayerEndings | Should -Be $endings
    }

    # The shared .NET CI runs the check on the kit's own solution too, and the fresh apps' probes are its sample and its
    # web UI fixture (ADR-0095).
    It 'passes the kit''s own solution' {
        @(Get-TestMatrixProblem -Solution (Join-Path $PSScriptRoot '..' '..' 'dotnet-agent-kit.slnx')) | Should -BeNullOrEmpty
    }

    Context 'run as a script' {
        BeforeAll {
            $script:check = Join-Path $PSScriptRoot '..' 'Test-TestMatrix.ps1'

            # ADR-0089, ADR-0090: how TST-003's findings count comes from a fixture, not the real rule's strength.
            function New-StrengthFile([string] $Strength) {
                $path = Join-Path $TestDrive "rule-strength-$(New-Guid).json"
                Set-Content -LiteralPath $path -Value "{ ""TST-003"": { ""strength"": ""$Strength"", ""scope"": [""core""], ""when"": [] } }"
                $path
            }

            function Invoke-Check([string] $Solution, [string] $Strength) {
                pwsh -NoProfile -File $script:check -Solution $Solution -RuleStrengthPath (New-StrengthFile $Strength) -ProfilePath (Join-Path $TestDrive 'no-profile.md') 2>&1 | Out-String
            }
        }

        It 'prints each problem and exits 1 while TST-003 is a must' {
            $solution = New-Solution (@{ 'App.Domain' = @{ 'Rule.cs' = 'class Rule { }' } } + $script:Architecture)

            $output = Invoke-Check $solution 'must'

            $LASTEXITCODE | Should -Be 1 -Because $output
            $output | Should -Match 'App\.Domain has no unit test project'
            $output | Should -Not -Match '::warning'
        }

        It 'prints each problem as a warning on the project''s file and exits 0 while TST-003 is a should' {
            $solution = New-Solution (@{ 'App.Domain' = @{ 'Rule.cs' = 'class Rule { }' } } + $script:Architecture)

            $output = Invoke-Check $solution 'should'

            $LASTEXITCODE | Should -Be 0 -Because $output
            $output | Should -Match '(?m)^::warning file=[^:]*src/App\.Domain/App\.Domain\.csproj::TST-003: App\.Domain has no unit test project'
            $output | Should -Match '1 test matrix problem.*warning.*TST-003 is a should'
        }

        # A project the solution lists but that isn't there is a broken solution, not TST-003's concern.
        It 'fails on a project the solution lists but that isn''t there, while TST-003 is a should' {
            $solution = New-Solution (@{ 'App.Domain' = @{}; 'App.Domain.Tests' = @{} } + $script:Architecture)
            Remove-Item -LiteralPath (Join-Path (Split-Path $solution) 'src' 'App.Domain') -Recurse

            $output = Invoke-Check $solution 'should'

            $LASTEXITCODE | Should -Be 1 -Because $output
            $output | Should -Match 'src/App\.Domain/App\.Domain\.csproj is in the solution but isn''t there'
            $output | Should -Match '1 project\(s\) the solution lists aren''t there'
            $output | Should -Not -Match '::warning'
        }

        # ADR-0090: a profile that rules TST-003 out (its scope doesn't name the app's types) sums the problems up as not
        # judged, as Test-EmptyProjects does for ARC-009.
        It 'sums up the problems as not judged, and exits 0, where the app profile rules TST-003 out' {
            $solution = New-Solution (@{ 'App.Domain' = @{ 'Rule.cs' = 'class Rule { }' } } + $script:Architecture)
            $strengths = Join-Path $TestDrive "rule-strength-$(New-Guid).json"
            Set-Content -LiteralPath $strengths -Value '{ "TST-003": { "strength": "must", "scope": ["web-api"], "when": [] } }'
            $appProfile = Join-Path $TestDrive "app-profile-$(New-Guid).md"
            Set-Content -LiteralPath $appProfile -Value "App types: maui`n"

            $output = pwsh -NoProfile -File $script:check -Solution $solution -RuleStrengthPath $strengths -ProfilePath $appProfile 2>&1 | Out-String

            $LASTEXITCODE | Should -Be 0 -Because $output
            $output | Should -Match '::notice::TST-003 skipped'
            $output | Should -Match '1 test matrix problem\(s\) in .* not judged: TST-003 doesn''t apply to this app'
        }
        It 'says so and exits 0 when every project has its test projects' {
            $solution = New-Solution (@{ 'App.Domain' = @{ 'Rule.cs' = 'class Rule { }' }; 'App.Domain.Tests' = @{} } + $script:Architecture)

            $output = Invoke-Check $solution 'must'

            $LASTEXITCODE | Should -Be 0 -Because $output
            $output | Should -Match 'Every production project in .* has the test projects TST-003 requires'
        }
    }
}
