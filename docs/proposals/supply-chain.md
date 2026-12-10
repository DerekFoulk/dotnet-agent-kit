---
topic: supply-chain
proposals:
  - id: SUP-001
    statement: "Every project restores with a package lock file, and CI restores in locked mode; the one exception is a project that pulls in SDK-implicit packages (trimming, AOT, Blazor WebAssembly), which may set RestorePackagesWithLockFile to false with a comment citing ADR-0020 until the SDK fixes dotnet/sdk#38200."
    why: "CI would restore exactly what was tested, and a tampered package would fail its hash check; SDK-implicit packages change with every SDK patch, so their lock files churn (ADR-0020). The trace of 2026-11-29 found no words of the owner adopting it: he accepted the brief as a whole, and NuGet's security page only describes lock files. So under his policy (ADR-0090 decision 17) it's a proposal until he adopts or drops it; Directory.Build.props still restores with lock files, as configuration."
    strength: must
    sources: ["ADR-0020"]
    origin:
      - part: "Every project restores with a package lock file"
        by: agent
        proposed: "2026-11-01, the brief's decision D20 (ADR-0020, PR 2)"
      - part: "CI restores in locked mode"
        by: agent
        proposed: "2026-11-01, the brief's decision D20 (ADR-0020, PR 2)"
      - part: "The exception for a project with SDK-implicit packages, until the SDK fixes dotnet/sdk#38200"
        by: agent
        proposed: "2026-11-01, commit e3da95ee, carrying ADR-0020's exception into the rule"
  - id: SUP-002
    statement: "Package versions live only in Directory.Packages.props (central package management), with transitive pinning on."
    why: "One reviewed file would control every version, including transitive ones. The owner accepted it only in a blanket answer to the agent's whole ratification table (2026-11-09), and no page the kit quotes asks for it, so under his policy (ADR-0090 decision 17) it's a proposal until he adopts or drops it; Directory.Packages.props still manages versions centrally, as configuration."
    strength: must
    sources: ["ADR-0020"]
    origin:
      - part: "Package versions live only in Directory.Packages.props, with transitive pinning on"
        by: agent
        proposed: "2026-11-01, the brief's core list (PR 2), carried into the kit's rules in PR 31"
  - id: SUP-003
    statement: "Packages come only from nuget.org, enforced by package source mapping in nuget.config that maps every package to nuget.org."
    why: "It would stop a package with the same name resolving from another feed (dependency confusion). NuGet's page allows a single feed or a private feed with upstreaming and only describes source mapping, so nuget.org alone is the kit's narrowing; the owner deferred it (2026-10-31) and accepted it only in a blanket answer (2026-11-09), so under his policy (ADR-0090 decision 17) it's a proposal. The part NuGet's page says, trusted sources and a nuget.config with clear elements so each package's feed is known, is SUP-013's, which holds the restore gate."
    strength: must
    origin:
      - part: "Packages come only from nuget.org"
        by: agent
        proposed: "2026-10-31, claude.ai, the brief's supply-chain row"
      - part: "Enforced by package source mapping that maps every package to nuget.org"
        by: agent
        proposed: "2026-10-31, claude.ai, the brief's supply-chain row"
  - id: SUP-004
    statement: "NuGet audits direct and transitive packages, and any known vulnerability fails the build."
    why: "A vulnerable package would be caught on the PR that adds it. The owner accepted it only in a blanket answer (2026-11-09), and NuGet's page describes the audit without asking for it, so under his policy (ADR-0090 decision 17) it's a proposal. What NuGet's page says to do about a known vulnerability is SUP-014's, which holds the audit's build gate."
    strength: must
    origin:
      - part: "NuGet audits direct and transitive packages"
        by: agent
        proposed: "2026-11-01, the brief's section 7 (PR 2)"
      - part: "Any known vulnerability fails the build"
        by: agent
        proposed: "2026-11-01, the brief's section 7 (PR 2)"
  - id: SUP-007
    statement: "A preview package needs an ADR."
    why: "An ADR would record why a preview package's risks are worth taking. The owner accepted it only with the brief as a whole (ADR-0016), so under his policy (ADR-0090 decision 17) it's a proposal. Not using deprecated components and assessing preview features' risks are SUP-015's, which holds the deprecated-package CI check."
    strength: must
    sources: ["ADR-0016"]
    origin:
      - part: "A preview package needs an ADR"
        by: agent
        proposed: "2026-11-01, the brief's decision D16 (ADR-0016, PR 2)"
  - id: SUP-012
    statement: "Every package a restore extracts carries a signature from a trusted signer: nuget.config sets signatureValidationMode to require and trusts only nuget.org's repository certificates, the ones its service index announces, clearing any signer a config above the repo adds. On macOS, where SUP-018 leaves verification off, the lock files' hashes hold a restore to the packages verified on Windows and Linux."
    why: "A package altered after nuget.org published it, or one from anywhere else, would fail its restore instead of reaching the build. NuGet's page calls requiring signed packages a policy you can opt into, and the owner accepted it only in a batch answer to the rules audit (2026-11-13), so under his policy (ADR-0090 decision 17) it's a proposal; nuget.config still requires signatures, as configuration. Leaving verification off on macOS is SUP-018's."
    strength: must
    sources: ["ADR-0066"]
    origin:
      - part: "Every restored package carries a trusted signature: signatureValidationMode require, only nuget.org's repository certificates from its service index, no signer a config above the repo adds"
        by: agent
        proposed: "2026-11-13, kit session 90a76337, the operations and supply-chain rules audit (ADR-0066)"
      - part: "On macOS, the lock files' hashes hold a restore to the packages verified on Windows and Linux"
        by: agent
        proposed: "2026-11-14, PR 69 (ADR-0066)"
  - id: SUP-019
    statement: "global.json pins the exact SDK with rollForward disable."
    why: "Every machine and CI would use the same SDK, which also stops lock-file churn. It was SUP-005's, and the owner's words there are about the latest stable version, not a pin, so under his policy (ADR-0090 decision 17) the pin is a proposal; an exact pin is narrower than 'latest stable'. global.json still pins the SDK, as configuration. On 2026-12-10 the owner chose the exact pin over latestPatch (ADR-0104), after an SDK patch broke locked restores on main; Microsoft Learn's upgrade page prescribes it for lock files."
    strength: must
    sources: ["ADR-0025", "ADR-0104"]
    origin:
      - part: "global.json pins the SDK"
        by: agent
        proposed: "2026-11-01, the checkpoint's decision D25 (ADR-0025, PR 2)"
      - part: "With rollForward disable"
        by: agent
        proposed: "2026-12-10, ADR-0104, which the owner accepted for global.json"
  - id: SUP-020
    statement: "release-please's CHANGELOG.md is, beside its manifest, a version record outside tags, and no build reads it."
    why: "release-please writes each release's notes to CHANGELOG.md (ADR-0022). It was SUP-006's: the option the owner picked named only the manifest, and an agent added CHANGELOG.md after review, so under his policy (ADR-0090 decision 17) it's a proposal."
    strength: should
    sources: ["ADR-0022"]
    origin:
      - part: "CHANGELOG.md is a version record outside tags too"
        by: agent
        proposed: "2026-11-04, PR 9, after review"
  - id: SUP-021
    statement: "GitHub Actions are pinned to a full commit SHA, and Dependabot's 14-day wait is for a NuGet or SDK major."
    why: "A tag can be moved to malicious code; a SHA can't. Both parts were SUP-008's. The owner accepted the SHA pins only in blanket answers (2026-10-25, to a whole checklist; 2026-11-09), and GitHub's secure-use page lists SHA pinning as something you can do where a workflow dependency lockfile can't be adopted, so it isn't an authority's requirement; the ask he answered with 'Yes, 7 and 14' said majors, and an agent kept the 14 days to NuGet and SDK majors. So under his policy (ADR-0090 decision 17) both are proposals; the kit's Actions setting and New-KitApp's still require SHA pins, as configuration."
    strength: must
    sources: ["ADR-0041"]
    origin:
      - part: "GitHub Actions are pinned to a full commit SHA"
        by: agent
        proposed: "2026-10-25, StarCitizenCcuTool session 7d44c7a2, the platinum checklist"
      - part: "The 14-day wait is for a NuGet or SDK major"
        by: agent
        proposed: "2026-11-09, PR 33"
---

# Supply chain proposals

Agents' proposals for `docs/standards/supply-chain.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
