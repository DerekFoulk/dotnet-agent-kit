# ADR-0106: Agents also merge Dependabot's pip and Docker patch and minor updates

- **Status:** Accepted
- **Date:** 2026-12-12

## Context

ADR-0041 lets an agent in auto mode merge Dependabot's patch and minor updates of NuGet packages, .NET tools and the .NET SDK. Every other ecosystem's PR waits for the owner. Since then `.github/dependabot.yml` has gained a `pip` entry for Locust (ADR-0062) and three `docker` entries: the gitleaks image (ADR-0060), the SQL Server image the sample's tests run (GAP-025) and the Playwright image the browser tests run in (ADR-0061). A `maven` entry keeps PMD current (ADR-0060).

On 2026-12-11 the owner merged six vetted Dependabot PRs by hand, because ADR-0041 didn't let an agent: the SQL Server image's new digest (184), PMD (189) and four Locust pins (190, 191, 192, 195). All six merged cleanly, and `main`'s CI stayed green. On 2026-12-12 he was asked "Let agents merge pip and Docker patch and minor updates from now on?" and answered "Yes, open that PR".

Three facts shape how far that goes:
- **What a Docker "patch or minor" is.** An image has no version of its own. Dependabot either moves the digest under the same tag (PR 184: `mssql/server:2025-latest`, a new build) or moves the tag. A moving tag that names a release line (`2025-latest`) stays within it; a bare `latest` can carry a new major. A tag's version means a SemVer major or minor only for a project that follows SemVer: Python's `3.12` → `3.13` can remove modules (PEP 594).
- **No wait for MCR images.** Dependabot finds no publication date for images on mcr.microsoft.com, so it applies no cooldown to them (GAP-046). PR 184 opened on 2026-12-08 and merged on 2026-12-11, three days later. ADR-0041's guard against a compromised release is the 7-day wait, so an image needs that wait checked another way. The image's build date (`created`, 2026-12-05 for PR 184's digest) can't do it: an image can be built long before it's published, and a reproducible build can carry an old date. The date of Dependabot's commit can: the image was public when Dependabot committed it (review 1 of this PR).
- **Two images can't be treated as routine.** The gitleaks image runs the secret scan, one of the hard limits (ADR-0100), so a change to what it runs is a change to how secrets are guarded. The Playwright image must move together with the `Microsoft.Playwright` package (ADR-0061), so its PR can't merge alone; Microsoft.Playwright's updates are already the owner's.

## Options

### Option 1: Keep pip and Docker the owner's

- **Trade-offs:** Nothing changes. The owner keeps merging Locust pins and image digests by hand, a few interruptions a month, for updates an agent vets anyway.
- **Reversibility:** Nothing to undo.
- **Risk:** Updates wait for the owner, as on 2026-12-11.

### Option 2: Every pip and Docker patch and minor update

- **Trade-offs:** The simplest wording, the same as ADR-0041's. But it hands the agent the secret scan's image and the Playwright image, which can't merge alone, and it leaves MCR images with no wait at all.
- **Reversibility:** Easy: the scope is text in "Working modes", `finish-work` and the README.
- **Risk:** A compromised MCR image merged on its first day; a gitleaks image change that weakens the secret scan, merged without the owner.

### Option 3: Pip and Docker, with Docker's classes written down, a 7-day age check for images, and the gitleaks and Playwright images left out

As Option 2, with these limits:
- pip: patch and minor updates, as for NuGet (a 0.x package and a major stay the owner's), from PRs that only move pins: a PR that adds or removes a package is the owner's. A package with a calendar version (`certifi` 2026.11.20, `gevent` 26.9.0, `packaging` 26.4) promises no compatibility, so its updates are the owner's too; a calendar version can look like SemVer, so the agent checks the project's versioning policy when it can't tell.
- Docker: a new digest under a tag that names a major (`2025-latest`) is a patch, when the image's labels show the same major and the same OS release in the old and new digests (a moving tag can switch its base OS); a tag change is classed by its version, as SemVer counts it, only when the image's project follows SemVer (a Python minor can remove modules, so it's the owner's); a change to anything else in the tag (its variant or OS), a tag that isn't a version, or a new digest under `latest`, is the owner's.
- Docker: the PR's last Dependabot commit is at least 7 days old, so the image has been public that long, the wait Dependabot gives every other update.
- Out of scope: the gitleaks image (the secret scan's, a hard limit), the Playwright image (moves with `Microsoft.Playwright`, ADR-0061) and Maven (PMD), which the owner's yes didn't name.

- **Trade-offs:** The routine bumps (Locust's pins, the SQL Server image's digest) merge without the owner, while the two images that touch a hard limit or can't merge alone stay his. An image PR waits up to 7 days after Dependabot's last commit to it. Some pins stay the owner's anyway: Locust pulls in 0.x packages (`bidict`, `flask-login`, `h11`), whose updates are his under ADR-0041.
- **Reversibility:** Easy: the same text as Option 2.
- **Risk:** Low. The agent reads the release notes and license as for NuGet, and CI runs the tests that use the image (the SQL Server tests) or the package (the load test) on the PR.

## Recommendation

Option 3: it gives the owner what he said yes to for the routine bumps, keeps ADR-0041's 7-day wait for images Dependabot doesn't hold back, and keeps the secret scan's image and the image that can't merge alone with him.

## Decision

The owner said yes to agents merging pip and Docker patch and minor updates on 2026-12-12 ("Yes, open that PR"). Option 3's limits beyond that yes are the agent's: the Docker classes and the label comparison, the 7-day wait from Dependabot's commit, leaving out the gitleaks image, the pip limits (only `requirements.in` and `requirements.txt` change, a PR that adds or removes a package is the owner's, and so is a calendar-versioned package), reading an image release's notes (for SQL Server, its cumulative update), and leaving out Maven (PMD) and the Playwright image, which the brief from the parent kit session (an agent) left out. They're shown to the owner with the PR before he says yes to merging it.

## Consequences

- AGENTS.md "Working modes" names pip packages and Docker images beside NuGet packages, .NET tools and the SDK, and names Maven (PMD), the gitleaks image and the Playwright image among what stays the owner's. The README says the same in its "Merging" row and "CI" section, and `.github/dependabot.yml`'s header says it too.
- `finish-work` step 5 says how to class a Docker update, which files a pip or Docker PR may change, that a pip PR adding or removing a package is the owner's, and how to check an image's age; the `reviewer` agent checks step 5's conditions on a Dependabot PR, as before.
- `tools/tests/RuleDrift.Tests.ps1` checks the five copies of the scope (AGENTS.md, `finish-work` step 5, the README's "Merging" row and "CI" section, and `.github/dependabot.yml`'s header). Each copy's list of what an agent merges must name every ecosystem in scope and none of the owner's kinds. Its list of what stays the owner's must name each of those kinds. So a copy can't fall behind, and a kind can't move from one list to the other unnoticed (CRF-003). `Set-AgentMode.ps1`'s report names pip packages and Docker images too, and its test checks it.
- Apps get the same scope: their AGENTS.md takes "Working modes" from the kit's (`{{KitSections}}`), and `finish-work` comes with the kit. The app template's only Docker entry is the Playwright image, which stays the owner's.
- This amends ADR-0041, whose Consequences now point here. ADR-0060's note that PMD and gitleaks updates stay the owner's still holds.
- What gets harder: an agent must read an image's tag, labels and commit date, not only a version number. If it can't tell, the PR is the owner's, as ADR-0041 already says.

## Pillars affected

- **Security:** an image PR waits 7 days from Dependabot's last commit, so the image has been public at least that long, as every other update waits from its release; the secret scan's image stays with the owner; the agent reads release notes and the license before merging, as for NuGet.
- **Reliability:** majors, 0.x packages and the Playwright image, which can't merge alone, stay with the owner; CI runs the tests that use each updated image or package.
- **Operational excellence:** Locust's pins and the SQL Server image's digest no longer wait for the owner.
- **Cost optimization, performance efficiency:** no change.

## Sources

- owner, 2026-12-12
- ADR-0041, ADR-0060, ADR-0061, ADR-0062, ADR-0100
- https://docs.github.com/en/code-security/dependabot/working-with-dependabot/dependabot-options-reference, retrieved 2026-12-12
- https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/, retrieved 2026-12-12
