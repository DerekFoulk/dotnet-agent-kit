#Requires -Version 7.6
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0.0' }

# Dependabot updates the lock file of the project that references a package, but not the lock files of
# projects that get it through a project reference under central package management
# (dependabot-core#13950), so locked restore fails in CI. The workflow refreshes them on Dependabot's
# NuGet PRs (research notes §3, checkpoint §1). Restore runs code from the PR, so it runs in a job with
# a read-only token; a second job that never runs restored code validates and pushes the lock files
# (Copilot review, PR 12). Apps restore in locked mode too, and their test projects reference their production
# projects, so the refresh is a shared workflow: the kit's dependabot-lockfiles.yml and every app's call it
# (ADR-0032, test drive 2026-11-29).

Describe 'dependabot-lockfiles.reusable.yml' {
    BeforeAll {
        Import-Module powershell-yaml
        $path = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'dependabot-lockfiles.reusable.yml'
        $text = if (Test-Path $path) { Get-Content -Raw $path } else { '' }
        $workflow = if ($text) { ConvertFrom-Yaml $text } else { @{} }
        $jobs = if ($workflow.ContainsKey('jobs')) { $workflow['jobs'] } else { @{} }
        $refresh = if ($jobs.ContainsKey('refresh')) { $jobs['refresh'] } else { @{} }
        $push = if ($jobs.ContainsKey('push')) { $jobs['push'] } else { @{} }
        $pin = if ($jobs.ContainsKey('pin-pmd')) { $jobs['pin-pmd'] } else { @{} }

        function Get-RunText([hashtable] $Job) {
            (@($Job['steps']) | Where-Object { $_ -and $_.ContainsKey('run') } | ForEach-Object { $_['run'] }) -join "`n"
        }
        $refreshRun = Get-RunText $refresh
        $pushRun = Get-RunText $push
        $pinRun = Get-RunText $pin
    }

    It 'is called by another workflow only, with the solution to restore and whether to pin PMD' {
        $on = if ($workflow.ContainsKey('on')) { $workflow['on'] } elseif ($workflow.ContainsKey($true)) { $workflow[$true] } else { $null }

        $on | Should -Not -BeNullOrEmpty
        @($on.Keys) | Should -Be @('workflow_call')
        $inputs = $on['workflow_call']['inputs']
        $inputs['solution']['type'] | Should -Be 'string'
        $inputs['solution']['required'] | Should -BeTrue
        # PMD's pin is the kit's own: only the kit has .config/pmd and tools/KitPmd.psm1 (ADR-0060).
        $inputs['pin-pmd']['type'] | Should -Be 'boolean'
        $inputs['pin-pmd']['default'] | Should -BeFalse
        @($inputs.Keys | Sort-Object) | Should -Be @('pin-pmd', 'solution')
    }

    It "only acts on Dependabot's own NuGet and SDK PRs in this repo (every condition must hold)" {
        # An SDK pin move changes SDK-implicit package versions, so its PR needs the refresh too (ADR-0104).
        $conditions = "$($refresh['if'])" -split '\s*&&\s*'

        $conditions | Should -Contain "github.actor == 'dependabot[bot]'"
        $conditions | Should -Contain "github.event.pull_request.user.login == 'dependabot[bot]'"
        $conditions | Should -Contain 'github.event.pull_request.head.repo.full_name == github.repository'
        $conditions | Should -Contain "(startsWith(github.head_ref, 'dependabot/nuget/') || startsWith(github.head_ref, 'dependabot/dotnet_sdk/'))"
        @($conditions | Where-Object { $_ -match '\|\|' }).Count | Should -Be 1 -Because 'only the branch test may offer alternatives'
    }

    It 'gives the workflow a read-only token by default' {
        $workflow['permissions'] | Should -Not -BeNullOrEmpty
        @($workflow['permissions'].Keys) | Should -Be @('contents')
        $workflow['permissions']['contents'] | Should -Be 'read'
    }

    Context 'refresh job: runs restore with a read-only token' {
        It 'has only read access' {
            $refresh['permissions'] | Should -Not -BeNullOrEmpty
            @($refresh['permissions'].Keys) | Should -Be @('contents')
            $refresh['permissions']['contents'] | Should -Be 'read'
        }

        It 'checks out the exact commit the run was for, without keeping the token' {
            $checkout = @($refresh['steps'] | Where-Object { $_ -and "$($_['uses'])" -like 'actions/checkout@*' })[0]

            $checkout | Should -Not -BeNullOrEmpty -Because 'the job checks out the PR'
            $checkout['with']['ref'] | Should -Be '${{ github.event.pull_request.head.sha }}'
            $checkout['with']['persist-credentials'] | Should -BeFalse
        }

        It 'refreshes every lock file of the solution it was given, without the NuGet audit, which CI runs anyway' {
            $refreshRun | Should -Match 'dotnet restore "\$SOLUTION" --force-evaluate'
            $refreshRun | Should -Match '-p:NuGetAudit=false'
            $step = @($refresh['steps'] | Where-Object { "$($_['run'])" -match 'dotnet restore' })[0]
            $step['env']['SOLUTION'] | Should -Be '${{ inputs.solution }}'
        }

        It 'counts root and new lock files as changes, and uploads only lock files' {
            $refreshRun | Should -Match "git status --porcelain -- '\*packages\.lock\.json'"
            $upload = @($refresh['steps'] | Where-Object { "$($_['uses'])" -like 'actions/upload-artifact@*' })[0]
            $upload | Should -Not -BeNullOrEmpty
            $refresh['outputs']['changed'] | Should -Not -BeNullOrEmpty
        }
    }

    Context 'push job: holds the write token and never runs restored code' {
        # GAP-023 (ADR-0060): one push job for both kinds of Dependabot PR, so one place holds the write token.
        It 'runs after either job, only when that job succeeded and changed something' {
            @($push['needs']) | Should -Be @('refresh', 'pin-pmd')
            # In ${{ }}: a bare ! at the start of a YAML value is a tag.
            "$($push['if'])" | Should -Match '^\$\{\{ !cancelled\(\) && '
            "$($push['if'])" | Should -Match "needs\.refresh\.result == 'success' && needs\.refresh\.outputs\.changed == 'true'"
            "$($push['if'])" | Should -Match "needs\.pin-pmd\.result == 'success' && needs\.pin-pmd\.outputs\.changed == 'true'"
        }

        It 'asks for only the permissions it needs: push the lock files, approve the CI runs' {
            @($push['permissions'].Keys | Sort-Object) | Should -Be @('actions', 'contents')
            @($push['permissions'].Values | Select-Object -Unique) | Should -Be @('write')
        }

        It 'never sets up .NET or runs dotnet' {
            $push.ContainsKey('steps') | Should -BeTrue
            @($push['steps'] | Where-Object { "$($_['uses'])" -like 'actions/setup-dotnet@*' }).Count | Should -Be 0
            $pushRun | Should -Not -Match '\bdotnet\b'
        }

        It 'validates every downloaded file before using it' {
            $pushRun | Should -Match 'packages\.lock\.json'
            $pushRun | Should -Match '\*\.csproj'
            $pushRun | Should -Match '\.\.'
            $pushRun | Should -Match 'jq -e'
        }

        It "commits only lock files and PMD's pin, with a Conventional subject" {
            $pushRun | Should -Match "(?m)^git add -- '\*packages\.lock\.json'$"
            # An app has no .config/pmd, and git add fails on a path that matches nothing.
            $pushRun | Should -Match '(?m)^if \[ "\$PMD_PIN" = "true" \]; then\s+git add -- \.config/pmd/pmd-dist-bin\.zip\.sha256\s+fi$'
            $pushRun | Should -Match '"chore\(deps\): refresh NuGet lock files"'
            $pushRun | Should -Match '"chore\(deps\): pin the SHA-256 of PMD''s release zip"'
            $pushRun | Should -Match 'git commit --quiet -m "\$subject"'
        }

        # The pin comes from a job that ran the PR's own copy of KitPmd.psm1, so this job trusts only its shape: one
        # regular file, one line of a SHA-256, two spaces and a release zip's name. A pin for another version than the
        # pom names is CI's to refuse (Get-PmdPin), as the lock files are locked restore's.
        It "validates PMD's pin before placing it, and runs no PowerShell or kit script" {
            $pushRun | Should -Match ([regex]::Escape("grep -Eqx '[0-9a-f]{64}  pmd-dist-[0-9]+\.[0-9]+\.[0-9]+-bin\.zip'"))
            $pushRun | Should -Match '"\$\(find \. -mindepth 1\)" != "\./pmd-dist-bin\.zip\.sha256"'
            $pushRun | Should -Match '\[ -L pmd-dist-bin\.zip\.sha256 \]'
            $pushRun | Should -Match '"\$\(wc -l < pmd-dist-bin\.zip\.sha256\)" -ne 1'
            $pushRun | Should -Match 'cp -- pmd-dist-bin\.zip\.sha256 "\$GITHUB_WORKSPACE/\.config/pmd/pmd-dist-bin\.zip\.sha256"'
            $pushRun | Should -Not -Match 'pwsh|Import-Module|tools/'
            @($push['steps'] | Where-Object { $_.ContainsKey('shell') }).Count | Should -Be 0
        }

        It "approves the CI runs its commit leaves waiting, and fails if CI didn't start or still waits" {
            $pushRun | Should -Match '--commit "\$sha"'
            $pushRun | Should -Match '--status action_required'
            $pushRun | Should -Match 'actions/runs/\$id/approve'
            $pushRun | Should -Match '--workflow ci\.yml'
            $pushRun | Should -Match 'still waiting for approval'
        }
    }

    # GAP-023 (ADR-0060): Dependabot moves PMD's version in .config/pmd/pom.xml; the zip's SHA-256 needs pinning too.
    Context "pin-pmd job: pins PMD's zip with a read-only token" {
        It "only acts on Dependabot's own maven PRs in this repo (every condition must hold)" {
            $conditions = "$($pin['if'])" -split '\s*&&\s*'

            "$($pin['if'])" | Should -Not -Match '\|\|'
            $conditions | Should -Contain "github.actor == 'dependabot[bot]'"
            $conditions | Should -Contain "github.event.pull_request.user.login == 'dependabot[bot]'"
            $conditions | Should -Contain 'github.event.pull_request.head.repo.full_name == github.repository'
            $conditions | Should -Contain "startsWith(github.head_ref, 'dependabot/maven/')"
            $conditions | Should -Contain 'inputs.pin-pmd'
        }

        It 'has only read access, and checks out the exact commit without keeping the token' {
            @($pin['permissions'].Keys) | Should -Be @('contents')
            $pin['permissions']['contents'] | Should -Be 'read'
            $checkout = @($pin['steps'] | Where-Object { $_ -and "$($_['uses'])" -like 'actions/checkout@*' })[0]
            $checkout | Should -Not -BeNullOrEmpty -Because 'the job checks out the PR'
            $checkout['with']['ref'] | Should -Be '${{ github.event.pull_request.head.sha }}'
            $checkout['with']['persist-credentials'] | Should -BeFalse
        }

        # GAP-029: Set-PmdPin checks the zip's signature against the kit's pinned PMD key before it pins the zip's hash.
        It "downloads the zip of the pom's version and its signature, and pins them through Set-PmdPin" {
            $pinRun | Should -Match '\$download = Get-PmdDownload -Path \.config/pmd'
            $pinRun | Should -Match 'curl --fail --silent --show-error --location --output \$zip \$download\.Url'
            $pinRun | Should -Match 'curl --fail --silent --show-error --location --output \$signature \$download\.SignatureUrl'
            $pinRun | Should -Match 'Set-PmdPin -Path \.config/pmd -Release \$release -Zip \$zip -Signature \$signature'
        }

        It "pins GitHub's digest for the release of the pom's version, through KitPmd.psm1, stopping on any failure" {
            $step = @($pin['steps'] | Where-Object { $_ -and "$($_['run'])" -match 'Set-PmdPin' })

            $step | Should -HaveCount 1
            $step[0]['shell'] | Should -Be 'pwsh'
            $step[0]['env']['GH_TOKEN'] | Should -Be '${{ github.token }}'
            $pinRun | Should -Match '\$PSNativeCommandUseErrorActionPreference = \$true'
            $pinRun | Should -Match 'Import-Module \./tools/KitPmd\.psm1'
            $pinRun | Should -Match 'gh api "repos/pmd/pmd/releases/tags/pmd_releases%2F\$\(\$download\.Version\)"'
        }

        It 'uploads only the pin file, and says whether it changed' {
            $pinRun | Should -Match "git status --porcelain -- \.config/pmd/pmd-dist-bin\.zip\.sha256"
            $upload = @($pin['steps'] | Where-Object { "$($_['uses'])" -like 'actions/upload-artifact@*' })
            $upload | Should -HaveCount 1
            $upload[0]['with']['name'] | Should -Be 'pmd-pin'
            $upload[0]['with']['path'] | Should -Be '.config/pmd/pmd-dist-bin.zip.sha256'
            $pin['outputs']['changed'] | Should -Not -BeNullOrEmpty
        }
    }

    It 'uses no stored secret' {
        $text | Should -Not -BeNullOrEmpty
        $text | Should -Not -Match 'secrets\.'
    }

    # A value from the event or an input pasted into a script could inject commands; values come in through env.
    It 'never puts a ${{ }} value into a script' {
        $text | Should -Not -BeNullOrEmpty
        foreach ($job in $jobs.Values) {
            foreach ($step in @($job['steps'] | Where-Object { $_ -and $_.ContainsKey('run') })) {
                $step['run'] | Should -Not -Match '\$\{\{' -Because "the step '$($step['name'])' runs a script"
            }
        }
    }

    It 'pins every action to a full commit SHA (SUP-008)' {
        # Each step's uses, from the parsed workflow: a comment's example of how an app calls it isn't a step.
        $uses = @($jobs.Values | ForEach-Object { @($_['steps']) } | Where-Object { $_ -and $_.ContainsKey('uses') } | ForEach-Object { $_['uses'] })

        @($uses).Count | Should -BeGreaterThan 0
        $uses | Should -Match '@[0-9a-f]{40}$'
    }
}

# The callers: the kit's own, and every app's from templates/app (ADR-0032). Each calls the shared workflow only on
# Dependabot's own PR, from a branch in the same repo, and grants it no more than its push job needs.
Describe 'the callers of dependabot-lockfiles.reusable.yml' {
    BeforeAll {
        Import-Module powershell-yaml
        $root = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
        function Read-Caller([string] $RelativePath) {
            $path = Join-Path $root $RelativePath
            # {{Name}} placeholders aren't YAML; ${{ }} expressions are plain strings.
            $text = if (Test-Path -LiteralPath $path) { (Get-Content -Raw -LiteralPath $path) -replace '\{\{[A-Za-z]+\}\}', 'X' } else { '' }
            $yaml = if ($text) { ConvertFrom-Yaml $text } else { @{} }
            $on = if ($yaml.ContainsKey('on')) { $yaml['on'] } elseif ($yaml.ContainsKey($true)) { $yaml[$true] } else { @{} }
            $jobs = if ($yaml.ContainsKey('jobs')) { $yaml['jobs'] } else { @{} }
            $job = if ($jobs.Count -eq 1) { @($jobs.Values)[0] } else { @{} }
            [pscustomobject]@{ Text = $text; Yaml = $yaml; On = $on; Jobs = $jobs; Job = $job }
        }
        # The conditions that make a PR Dependabot's own, from a branch in the caller's repo.
        $dependabot = @(
            "github.actor == 'dependabot[bot]'"
            "github.event.pull_request.user.login == 'dependabot[bot]'"
            'github.event.pull_request.head.repo.full_name == github.repository'
        )
    }

    Context '<Name>' -ForEach @(
        @{ Name = 'the app''s caller'; File = 'templates/app/.github/workflows/dependabot-lockfiles.yml'
            Uses = 'DerekFoulk/dotnet-agent-kit/.github/workflows/dependabot-lockfiles.reusable.yml@X # X'
            Branches = "startsWith(github.head_ref, 'dependabot/nuget/')"; Solution = 'X.slnx'; PinPmd = $null }
        @{ Name = 'the kit''s caller'; File = '.github/workflows/dependabot-lockfiles.yml'
            Uses = './.github/workflows/dependabot-lockfiles.reusable.yml'
            Branches = "(startsWith(github.head_ref, 'dependabot/nuget/') || startsWith(github.head_ref, 'dependabot/dotnet_sdk/') || startsWith(github.head_ref, 'dependabot/maven/'))"
            Solution = 'dotnet-agent-kit.slnx'; PinPmd = $true }
    ) {
        BeforeAll { $caller = Read-Caller $File }

        It 'runs on pull requests only, with a read-only token by default' {
            $caller.Text | Should -Not -BeNullOrEmpty -Because "$File refreshes the lock files Dependabot misses"
            @($caller.On.Keys) | Should -Be @('pull_request')
            @($caller.Yaml['permissions'].Keys) | Should -Be @('contents')
            $caller.Yaml['permissions']['contents'] | Should -Be 'read'
        }

        It 'lets a newer Dependabot run for the same PR replace an older one, and nothing else' {
            $caller.Yaml.ContainsKey('concurrency') | Should -BeTrue -Because "$File holds the concurrency group"
            "$($caller.Yaml['concurrency']['group'])" | Should -Match 'github\.head_ref'
            "$($caller.Yaml['concurrency']['group'])" | Should -Match 'github\.actor'
            $caller.Yaml['concurrency']['cancel-in-progress'] | Should -BeTrue
        }

        It 'calls the shared workflow, pinned, with its solution, in one job' {
            $caller.Jobs.Count | Should -Be 1
            $caller.Text | Should -Match ([regex]::Escape("uses: $Uses"))
            $caller.Job['with']['solution'] | Should -Be $Solution
            $caller.Job['with']['pin-pmd'] | Should -Be $PinPmd
        }

        It "only calls it on Dependabot's own PRs in this repo (every condition must hold)" {
            $conditions = @("$($caller.Job['if'])" -split '\s*&&\s*')

            foreach ($condition in $dependabot + $Branches) { $conditions | Should -Contain $condition }
            $conditions.Count | Should -Be ($dependabot.Count + 1)
        }

        It 'grants only what the push job needs, pushing the lock files and approving the CI runs, and no secret' {
            @($caller.Job['permissions'].Keys | Sort-Object) | Should -Be @('actions', 'contents')
            @($caller.Job['permissions'].Values | Select-Object -Unique) | Should -Be @('write')
            $caller.Job.ContainsKey('secrets') | Should -BeFalse
            $caller.Text | Should -Not -Match 'secrets\.'
        }
    }
}
