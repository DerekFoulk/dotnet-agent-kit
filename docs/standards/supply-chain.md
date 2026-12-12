---
topic: supply-chain
rules:
  - id: SUP-005
    statement: "Use the latest stable version of C# and .NET, not a prerelease."
    why: "The owner tries to use the latest stable version of C# and .NET, as part of the platinum standard he asked for (2026-10-27), which rules out a prerelease SDK. On 2026-12-04 he said the latest stable .NET is the target whether or not it's an LTS release (ADR-0105, which supersedes ADR-0005's LTS target). He made this rule a kit default, a must, on 2026-11-30. Pinning the SDK in global.json was the agent's, retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17); it's rule SUP-019 since he adopted the exact pin on 2026-12-10."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Use the latest stable version of C# and .NET, not a prerelease"
        by: owner
        words: "I try to use the latest stable version of C# and .NET too. All of the things that a platinum-standard solution would do- I need you to."
        said: "2026-10-27, StarCitizenCcuTool session 7d44c7a2"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
      - part: "The latest stable .NET, whether or not it's an LTS release"
        by: owner
        words: "we should support the latest .NET regardless of LTS or not"
        said: "2026-12-04, kit session local_35834b75 (Kit machine setup and handoff)"
    sources: ["owner, 2026-12-04", "owner, 2026-11-30", "owner, 2026-10-27", "owner, 2026-11-29"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit]
        how: "pester: tools/tests/BuildConfig.Tests.ps1 fails when the kit's global.json allows a prerelease SDK (ADR-0104), or when a kit project doesn't target the .NET of the SDK global.json pins (ADR-0105)"
      - kind: advisory
        in: [kit, app]
        how: "no prereleases: no check reads an app's projects' target frameworks or its global.json, or a project's C# version, so code review checks that global.json allows no prerelease SDK and no project targets a prerelease .NET or C#; and no check fails when a newer stable .NET ships while global.json stays behind, so 'latest' rests on Dependabot's PR for each new SDK (.github/dependabot.yml) and the owner merging it, since a major is his (ADR-0041); tools/Initialize-DevMachine.ps1 reports an SDK that doesn't satisfy global.json, with the fix"
    paths: ["global.json", "Directory.Build.props", "**/*.csproj"]
  - id: SUP-006
    statement: "Builds take their version only from git tags through MinVer; release-please's .release-please-manifest.json is the one version record outside tags, and no build reads it."
    why: "Release tags are the single source of version numbers (ADR-0019), and release-please needs its manifest to propose the next version (ADR-0022). The owner picked this wording from the agent's options (2026-11-04). CHANGELOG.md, which release-please also writes and an agent named here after review in PR 9, is proposal SUP-020 now: retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17). He made it a kit default, a must, on 2026-11-30."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Builds take their version only from git tags through MinVer"
        by: agent
        words: "Allow the manifest (Recommended)"
        approved: "2026-11-04, kit session 90a76337, picking the agent's option for rewording SUP-006"
      - part: "release-please's manifest is the one version record outside tags, and no build reads it"
        by: agent
        words: "Allow the manifest (Recommended)"
        approved: "2026-11-04, kit session 90a76337, picking the agent's option for rewording SUP-006"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "ADR-0019", "ADR-0022", "owner, 2026-11-04", "owner, 2026-11-29"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: MinVer global package reference with tag prefix v; tools/tests/BuildConfig.Tests.ps1 (version from the tag) and tools/tests/ReleaseConfig.Tests.ps1 (release-please config)"
    paths: ["Directory.Build.props", "Directory.Packages.props", "release-please-config.json", ".release-please-manifest.json"]
  - id: SUP-008
    statement: "Dependabot keeps every dependency current, GitHub Actions, packages and the tools CI downloads (such as PMD and the gitleaks image) alike, so no tool is an outlier, waiting 7 days before proposing a version and 14 for a major."
    why: "A release that's pulled or found compromised in its first days never reaches a PR. The owner chose the waits (2026-11-09) and pushed back on a tool Dependabot couldn't watch, which would be an outlier (2026-11-12, ADR-0060). Pinning GitHub Actions to a full commit SHA, and keeping the 14 days to a NuGet or SDK major, were the agent's, and are proposal SUP-021 now: retired from this rule 2026-11-29 by his policy (ADR-0090 decision 17). He made it a kit default, a must, on 2026-11-30."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Dependabot keeps every dependency current, the tools CI downloads included, so no tool is an outlier"
        by: owner
        words: "I don't love this. Doesn't Dependabot handle all of the other tools' updates? This would be an outlier, yes? What would have to be done differently to enable Dependabot updates for this tool?"
        said: "2026-11-12, kit session 90a76337 (ADR-0060)"
      - part: "Dependabot waits 7 days before proposing a version, and 14 for a major"
        by: agent
        words: "Yes, 7 and 14"
        approved: "2026-11-09, kit session 90a76337, answering the agent's ask to wait 7 days, and 14 for majors (PR 33)"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "owner, 2026-11-09", "owner, 2026-11-12", "owner, 2026-11-29", "ADR-0041", "ADR-0060"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: tools/tests/Dependabot.Tests.ps1 checks the 7- and 14-day waits in the kit's and the app template's dependabot.yml, and that it watches the manifests pinning the two tools the shared .NET CI downloads, PMD and the gitleaks image (SharedCi.Tests.ps1 checks the CI reads only those pins), and the Playwright image pin in .config/playwright, in the kit and the app template (GAP-033: Invoke-WithPlaywrightImage.Tests.ps1 checks the kit's pin matches its Microsoft.Playwright version); PMD's pin is the SHA-256 of a zip whose signature verified against PMD's release key, pinned by fingerprint in .config/pmd (KitPmd.Tests.ps1, ADR-0060)"
    paths: [".github/**"]
  - id: SUP-009
    statement: "Every build of a solution with projects writes a CycloneDX SBOM of its shipped projects, leaving out every project MSBuild marks as a test project and every benchmarks project (ADR-0062), and keeps it as the run's 'sbom' artifact."
    why: "When a package is found vulnerable, the SBOM answers which builds ship it; the kit's way of keeping the SBOM the Microsoft cloud security benchmark guidance asks for (SUP-016) (GAP-013)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["ADR-0055"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: dotnet-ci.reusable.yml runs the CycloneDX .NET tool at the version .config/dotnet-tools.json pins, on the solution filter tools/New-ShippedSolutionFilter.ps1 writes of the projects MSBuild doesn't mark IsTestProject and whose names don't end in .Benchmarks, and uploads the SBOM, failing when it's missing; tools/tests/SharedCi.Tests.ps1 and New-ShippedSolutionFilter.Tests.ps1 check them; while this rule is a should, a failed SBOM step is a warning (the SBOM made (SUP-009) step reports it through Write-RuleFinding), and so is a failed SharedCi.Tests check of it (its Pester tag, Invoke-KitTests.ps1, ADR-0090 decision 13)"
    paths: [".github/workflows/**", ".config/dotnet-tools.json"]
  - id: SUP-010
    statement: "Every public repo runs OpenSSF Scorecard through the kit's scorecard.reusable.yml on each push to main and weekly, publishing its score and uploading its findings to code scanning, with only the security-events and id-token write permissions the action documents; a private repo skips it."
    why: "Scorecard checks the supply-chain practices from outside, with a public score that shows drift (GAP-014); publishing needs the action's workflow restrictions (SUP-017)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    when: [is-public-repo]
    sources: ["ADR-0056"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: scorecard.yml in the kit and in the app template call scorecard.reusable.yml, which reads the repo's visibility from the API and skips a private repo; tools/tests/SharedCi.Tests.ps1 checks the triggers, the permissions, the pins, the skip and each publishing restriction; while this rule is a should, a failed check is a warning (its Pester tag, Invoke-KitTests.ps1, ADR-0090 decision 13); the test also checks the SHA pins, which proposal SUP-021 holds, so its tags are SUP-010 and SUP-021"
      - kind: advisory
        in: [app]
        how: "an app made before it adds the template's scorecard.yml by hand (WorkflowByHand)"
    paths: [".github/workflows/**"]
  - id: SUP-011
    statement: "Workloads such as MAUI install at the workload set whose version is the SDK's own (dotnet workload restore --version with the version dotnet --version prints), never the latest."
    why: "Unpinned workloads change under a build without any commit; a workload set ships with each SDK release and moves with the SDK pin. sdk.workloadVersion in global.json would pin it too, but every build then fails on a machine without that set (ADR-0059)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["ADR-0059"]
    scope: [maui]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: dotnet-ci.reusable.yml's ui job restores workloads with --version (dotnet --version), and tools/tests/SharedCi.Tests.ps1 fails on an unpinned workload install or update; while this rule is a should, a failed check is a warning (its Pester tag, Invoke-KitTests.ps1, ADR-0090 decision 13)"
    paths: [".github/workflows/**", "global.json"]
  - id: SUP-013
    statement: "Use package sources that you trust; knowing which feed each package comes from is a best practice against known attacks such as dependency confusion. Add a nuget.config at the root of the repo; adding clear elements to it, so no user or machine specific configuration applies, is recommended."
    why: "When a package can come from any of several feeds, a malicious package of the same name can win (dependency confusion)."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-09"
    sources: ["https://learn.microsoft.com/nuget/concepts/security-best-practices, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/nuget/concepts/security-best-practices"
        retrieved: "2026-11-17"
        text: "Use package sources that you trust."
      - source: "https://learn.microsoft.com/nuget/concepts/security-best-practices"
        retrieved: "2026-11-17"
        text: "To ensure your build is predictable and secure from known attacks such as Dependency Confusion, knowing what specific feed(s) your packages are coming from is a best practice."
      - source: "https://learn.microsoft.com/nuget/concepts/security-best-practices"
        retrieved: "2026-11-17"
        text: "Add a nuget.config file in the root of your project repository. This is considered a best practice as it promotes repeatability and ensures that different users have the same NuGet configuration. We recommend adding clear elements to ensure no user or machine specific configuration is applied."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks the sources nuget.config names; mapping every package to nuget.org is proposal SUP-003's"
      - kind: gate
        in: [kit, app]
        how: "restore: nuget.config's clear elements drop every source a config above the repo adds, so each package's feed is the one nuget.config names; a restore from another feed fails because nuget.config is configuration, whatever this rule's strength"
    paths: ["nuget.config"]
  - id: SUP-014
    statement: "When NuGet warns that a package your project uses has a known vulnerability, you should quickly take action; when a new security vulnerability is discovered, you must determine whether you are impacted and, if so, update to the latest version and security patch available."
    why: "By the time NuGet warns, the vulnerability is publicly known, so attackers can already build on it."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-09"
    sources: ["https://learn.microsoft.com/nuget/concepts/security-best-practices, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/nuget/concepts/security-best-practices"
        retrieved: "2026-11-17"
        text: "Therefore, when you get a warning that a package your project is using has a known vulnerability, you should quickly take action."
      - source: "https://learn.microsoft.com/nuget/concepts/security-best-practices"
        retrieved: "2026-11-17"
        text: "When a new security vulnerability is discovered, you must determine whether you are impacted, and if so, update to the latest version and security patch available."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that a NuGet audit warning is answered"
      - kind: gate
        in: [kit, app]
        how: "build: NuGetAudit with NuGetAuditMode all audits direct and transitive packages, and TreatWarningsAsErrors fails the build on a known vulnerability (NU1901 to NU1904), so its warning is acted on; failing the build on every one is proposal SUP-004's"
    paths: ["Directory.Build.props", "Directory.Packages.props"]
  - id: SUP-015
    statement: "Don't use deprecated components, and carefully assess the risks of using preview features."
    why: "A deprecated component won't get fixes, and a preview feature can change or go away."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "ADR-0016"
    sources: ["https://learn.microsoft.com/azure/well-architected/architect-role/fundamentals, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/azure/well-architected/architect-role/fundamentals"
        retrieved: "2026-11-17"
        text: "Don't use deprecated components and carefully assess the risks of using preview features."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks for deprecated components and that a preview package's risks were assessed; an ADR for one is proposal SUP-007's"
      - kind: gate
        in: [kit, app]
        how: "ci: dotnet-ci.reusable.yml runs tools/Test-DeprecatedPackages.ps1, which fails on a deprecated package"
    paths: ["Directory.Packages.props"]
  - id: SUP-016
    statement: "Maintain a Software Bill of Materials (SBOM) in an industry-standard format (SPDX or CycloneDX) for regulatory compliance and incident response readiness."
    why: "When a package is found vulnerable, the SBOM answers which builds ship it (GAP-013)."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/security/benchmark/azure/mcsb-v2-devops-security, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/security/benchmark/azure/mcsb-v2-devops-security"
        retrieved: "2026-11-17"
        text: "Maintain Software Bill of Materials (SBOM) in industry-standard formats (SPDX, CycloneDX) for regulatory compliance and incident response readiness."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks the SBOM format; SUP-009's CI gate writes and uploads the SBOM"
    paths: [".github/workflows/**", ".config/dotnet-tools.json"]
  - id: SUP-017
    statement: "When a Scorecard workflow publishes its results, give it no workflow-level write permissions and only the job with ossf/scorecard-action the id-token: write permission; that job should run on one of the Ubuntu hosted runners."
    why: "Scorecard's API checks the producing workflow against these rules and may reject the results otherwise."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://github.com/ossf/scorecard-action, retrieved 2026-11-17"]
    quotes:
      - source: "https://github.com/ossf/scorecard-action"
        retrieved: "2026-11-17"
        text: "If publishing results, our API enforces certain rules on the producing workflow, which may reject the results."
      - source: "https://github.com/ossf/scorecard-action"
        retrieved: "2026-11-17"
        text: "No workflow level write permissions."
      - source: "https://github.com/ossf/scorecard-action"
        retrieved: "2026-11-17"
        text: "Only the job with ossf/scorecard-action can use id-token: write permissions."
      - source: "https://github.com/ossf/scorecard-action"
        retrieved: "2026-11-17"
        text: "The job should run on one of the Ubuntu hosted runners."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks the Scorecard workflow's permissions; SUP-010's SharedCi tests check them in the kit's shared workflow"
    paths: [".github/workflows/**"]
  - id: SUP-018
    statement: "On macOS, where it isn't currently supported, NuGet signed-package verification should not be enabled: leave it disabled by default. Don't use signed-package verification with .NET SDK versions earlier than 6.0.400."
    why: "Signed-package verification isn't supported on macOS, so SUP-012's trusted-signer rule can't apply to a macOS restore."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/core/tools/nuget-signed-package-verification, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/core/tools/nuget-signed-package-verification"
        retrieved: "2026-11-17"
        text: "However, we recommend that you don't enable verification."
      - source: "https://learn.microsoft.com/dotnet/core/tools/nuget-signed-package-verification"
        retrieved: "2026-11-17"
        text: "Although signed-package verification functionality was added in .NET 5 SDK's, the functionality isn't currently supported on macOS. Don't use signed-package verification with .NET SDK versions earlier than 6.0.400. Leave it disabled by default."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that no workflow or config enables DOTNET_NUGET_SIGNATURE_VERIFICATION for a macOS restore; SUP-012's gates cover Windows and Linux"
    paths: ["nuget.config", ".github/workflows/**"]
  - id: SUP-019
    statement: "global.json pins the exact SDK with rollForward disable."
    why: "A package lock file doesn't isolate the dependency graph from SDK changes, Microsoft Learn's upgrade page says, and it prescribes pinning the SDK and disabling roll-forward. Under latestPatch, CI rolled forward to SDK 10.0.405 on 2026-12-09, which moved an SDK-implicit package and failed locked restores on main. The agent proposed the pin (ADR-0025, then ADR-0104's exact pin); the owner chose it (\"Yes, pin exactly\") and made it a kit default on 2026-12-10. SDK patches reach the pin through Dependabot's dotnet-sdk updates, and the lock-file workflow refreshes the lock files in the same PR."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "global.json pins the exact SDK with rollForward disable"
        by: agent
        words: "Yes, make it a kit default (Recommended)"
        approved: "2026-12-10, kit session 90a76337, his pick of the exact pin as a kit default, a must, after choosing it for global.json (\"Yes, pin exactly\")"
    sources: ["owner, 2026-12-10", "ADR-0104", "https://learn.microsoft.com/dotnet/core/install/upgrade#package-lock-files, retrieved 2026-12-10"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit]
        how: "pester: tools/tests/BuildConfig.Tests.ps1 fails when the kit's global.json doesn't pin an exact SDK version with rollForward disable"
      - kind: advisory
        in: [app]
        how: "an app gets the kit's global.json from Export-KitApp and each kit sync (Sync-KitApp); code review checks that an app's global.json still pins an exact version with rollForward disable"
    paths: ["global.json"]
---

# Supply chain

Dependencies and build tools can be trusted (brief §7, backed by OpenSSF guidance). An agent wrote this checklist. Under the owner's policy of 2026-11-29 (ADR-0090 decision 17), a kit rule here holds only his own words or a wording he adopted: SUP-005, SUP-006 and SUP-008, each a must he made a kit default on 2026-11-30. The agent's parts of the old rules are proposals in `docs/proposals/supply-chain.md`: SUP-001 to SUP-004, SUP-007 and SUP-012 moved there, less the parts SUP-013, SUP-015 and SUP-018 hold, and SUP-019 to SUP-021 hold the parts SUP-005, SUP-006 and SUP-008 lost; the configuration they describe (lock files, central package management, source mapping, the audit, signature validation, SHA pins) is unchanged. `origin` gives dates in UTC, so a decision on a Pacific evening carries the next day's date there. SUP-009 and SUP-010 came later, so they're `should` until he makes one a `must` (ADR-0090). SUP-013 to SUP-018 each say only what the cited pages say, with the quotes, and each has its page's strength; SUP-013, SUP-014 and SUP-015 hold the restore, audit and deprecated-package gates the retired rules had.
