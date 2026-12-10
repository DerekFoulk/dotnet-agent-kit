# ADR-0104: Pin the exact SDK with rollForward disable

- **Status:** Accepted
- **Date:** 2026-12-10

## Context

ADR-0025 pinned the SDK in `global.json` with `rollForward: latestPatch`, so every machine and CI used one feature band while picking up newer patches in it. CI's `setup-dotnet` reads `global.json` (`global-json-file`), so it installed the newest patch of that band.

On 2026-12-09 Microsoft shipped SDK 10.0.405 with runtime 10.0.16. CI moved to it unasked. The SDK adds an implicit `Microsoft.AspNetCore.App.Internal.Assets` reference whose version follows the SDK's runtime, so `fixtures/WebUi/src/Kit.WebUi` now asked for `[10.0.16, )` while its `packages.lock.json` held 10.0.15. The locked restore failed with NU1004, and every CI run on `main` and on every open pull request went red, without any commit to the repo.

Microsoft Learn's "Upgrade to a new .NET version" page covers this case under "Package lock files": "A package lock file doesn't isolate the dependency graph from SDK changes. The .NET SDK includes NuGet and controls parts of the restore process. To prevent an SDK update from changing the lock file unexpectedly, pin the SDK version and disable roll-forward." Its steps set the exact SDK version and `"rollForward": "disable"` in `global.json`, then turn on lock files and locked mode, which the kit already does (ADR-0020).

## Options

### Option 1: `rollForward: disable`, with Dependabot moving the pin

- **Trade-offs:** Every machine and CI use exactly one SDK, so a lock file can change only in a commit. A new SDK patch, security fixes included, reaches the build only through a pin change: Dependabot's `dotnet-sdk` version update proposes it, and the lock-file workflow, which now also runs on `dependabot/dotnet_sdk/` branches, refreshes the lock files in the same pull request. Each machine needs the exact pinned SDK, which `tools/Initialize-DevMachine.ps1` installs.
- **Reversibility:** Easy: one line in `global.json`.
- **Risk:** Medium. The GitHub Advisory Database doesn't cover the .NET SDK, so Dependabot never opens a security update for it: an SDK security patch arrives as a version update, after the `dotnet-sdk` cooldown in `.github/dependabot.yml` (7 days for a patch). Under latestPatch, CI took it the same day.

### Option 2: keep `rollForward: latestPatch` (ADR-0025)

- **Trade-offs:** Patches arrive without a pull request, but any SDK release can break locked restores on `main` with no commit, as on 2026-12-09.
- **Reversibility:** Easy.
- **Risk:** High. It recurs with every SDK release that moves an SDK-implicit package.

### Option 3: keep `latestPatch` and stop locking the projects that take SDK-implicit packages

- **Trade-offs:** ADR-0020 already allows switching lock files off for an affected project, and proposal SUP-001 carries that exception. It would fix this symptom, but every project that takes an SDK-implicit package (any Blazor or web project here) would lose its locked restore.
- **Reversibility:** Easy.
- **Risk:** Medium. Unlocked restores can drift, and the next SDK-implicit package breaks another project. This ADR keeps lock files on where ADR-0020 allowed turning them off.

## Recommendation

Option 1. It is what Microsoft Learn prescribes for lock files, and it makes every change to the build a commit.

## Decision

Accepted as recommended (owner, 2026-12-10: "Yes, pin exactly"). This supersedes ADR-0025.

## Consequences

- `global.json` keeps its exact version, 10.0.404, and sets `"rollForward": "disable"`. CI's `setup-dotnet` then installs exactly that SDK, which matches the lock files on `main` again.
- `tools/tests/BuildConfig.Tests.ps1` fails if `global.json` drops the exact pin, allows roll-forward, or allows a prerelease.
- Apps get the same `global.json` through `Export-KitApp.ps1`.
- `tools/Initialize-DevMachine.ps1` already accepts `disable` and installs the exact pinned version; its message now names this ADR.
- Proposal SUP-019 and SUP-005's `why` now describe the exact pin.
- `.github/workflows/dependabot-lockfiles.yml` and its reusable workflow refresh lock files on Dependabot's `dotnet_sdk` PRs too; `tools/tests/DependabotLockfiles.Tests.ps1` checks it.
- Follow-up: apps get `global.json` through the kit's sync PR, which doesn't refresh lock files, so an app with an SDK-implicit package needs that refresh too (tracked in an issue).
- What gets harder: every SDK patch is a pull request, and a machine without the exact SDK can't build until it installs it.

## Pillars affected

Reliability: builds and locked restores change only with a commit. Security: SDK patches, security fixes included, arrive through Dependabot version updates after the `dotnet-sdk` cooldown, not the same day. Operational excellence: `main` can't go red without a commit.

## Sources

- https://learn.microsoft.com/dotnet/core/install/upgrade#package-lock-files, retrieved 2026-12-10
- https://learn.microsoft.com/dotnet/core/tools/global-json, retrieved 2026-12-10
- https://learn.microsoft.com/nuget/reference/errors-and-warnings/nu1004, retrieved 2026-12-10
- owner, 2026-12-10
