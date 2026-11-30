---
topic: security
rules:
  - id: SEC-001
    statement: "No secrets in any repo, whatever its type: no keys, tokens, passwords or connection strings with credentials, in any file or commit, the whole history included."
    why: "A committed secret must be treated as leaked, even after deletion; what to do once one is exposed is SEC-016's, and Microsoft's part, never storing passwords or other sensitive data in source code or configuration files, is ASP-002's. An agent wrote this rule in the kit's brief (section 7); the owner adopted it on 2026-11-30 (\"Needs to be adopted\"), and it has no onboarding card: the new-app intake never asks about it (ADR-0102's build will record that on the rule). It's one of the hard limits."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "No secrets in any repo, whatever its type: no keys, tokens, passwords or connection strings with credentials, in any file or commit, the whole history included"
        by: agent
        words: "Needs to be adopted. I don't believe a card is necessary for this during onboarding..."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
    sources: ["owner, 2026-11-30", "ADR-0024"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: gitleaks scans every commit HEAD reaches: dotnet-ci.reusable.yml on every pull request and push to main, and secret-scan.reusable.yml on every push to another branch and every tag push"
      - kind: gate
        in: [kit, app]
        how: "github: secret scanning and push protection, on in the kit and turned on by New-KitApp in a public app (tools/tests/New-KitApp.Tests.ps1), block a push that holds a known provider's secret; non-provider patterns are off, a repo setting that is the owner's call"
    paths: ["**"]
  - id: SEC-003
    statement: "Agents ask the owner before something destructive (deleting anything on GitHub or unmerged work, force-pushing or rewriting history), and before spending money or touching cloud resources, making anything public, changing main's protection (its ruleset, branch protection or merge settings), removing or weakening a secret scan, or installing software; a change to the hard limits (these asks, and how secrets and releases are guarded) merges only on the owner's yes for that PR; and agents never merge a release PR or publish a release: releases are the owner's."
    why: "The owner asked agents to police their own commands and \"only ask me before something destructive and/or for releases\" (2026-11-11), and wishes \"to maintain control of releases\" (2026-11-08); on 2026-11-29 he picked, as a question of its own, that only changes touching the floor (secrets, main protection, releases, money, cloud, deletions, installs) need his yes, and then added making a repo public. The rest of the old list, the asks before creating an app repo, removing or weakening a required CI check, turning off Dependabot alerts or security updates, adding a connector, switching the working mode or doing anything else that can't be undone, and review mode's extra asks, were an agent's and moved to proposal SEC-026, retired 2026-11-29 by his policy (ADR-0090 decision 17); their prompts in .claude/settings.json still ask, as configuration."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "ask before something destructive: deleting anything on GitHub or unmerged work, force-pushing or rewriting history"
        by: owner
        words: "I'm gonna click \"Always allow\", but I'd prefer it if you'd police your own commands and only ask me before something destructive and/or for releases."
        said: "2026-11-11, kit session 90a76337"
      - part: "ask before spending money or touching cloud resources"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, his pick, from three options, of the one whose floor (secrets, main protection, releases, money, cloud, deletions, installs) only he can loosen"
      - part: "ask before making anything public, and a change to that ask needs his yes"
        by: agent
        words: "Yes, add it (Recommended)"
        approved: "2026-11-29, kit session 90a76337, his answer to a question of its own: should changing the rules that ask before making a repo public also need his yes"
      - part: "ask before changing main's protection: its ruleset, branch protection or merge settings"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick, whose floor names main protection"
      - part: "ask before removing or weakening a secret scan"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick, whose floor names secrets"
      - part: "ask before installing software"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick, whose floor names installs, and his 'Yes, build 1-6 (Recommended)' to settings fixes under which every install still asks"
      - part: "a change to these asks, or to how secrets or releases are guarded, merges only on the owner's yes for that PR"
        by: agent
        words: "Yes only for the floor (Recommended)"
        approved: "2026-11-29, kit session 90a76337, the same pick ('Your yes only for changes that touch the floor'), with visibility added by his 'Yes, add it (Recommended)'"
      - part: "agents never merge a release PR"
        by: owner
        words: "I do wish for you to not automatically complete/merge release PRs. I wish to maintain control of releases."
        said: "2026-11-08, kit session 90a76337"
      - part: "agents never publish a release: releases are the owner's"
        by: owner
        words: "I wish to maintain control of releases."
        said: "2026-11-08, kit session 90a76337"
    sources: ["owner, 2026-11-08", "owner, 2026-11-11", "owner, 2026-11-29", "ADR-0035", "ADR-0100"]
    scope: core
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "claude settings: .claude/settings.json asks in both modes before installs, New-KitApp (in the kit only: an app's copy leaves out rules for kit scripts the app doesn't get), switching with Set-AgentMode, git reset --hard, git clean, deleting or force-pushing, changing visibility, rulesets, branch protection or merge settings, deleting a repo, releases, gh api calls that write, and edits to agent config, connectors and the mode files; review mode adds asks before merging, repo-settings edits, packages and build or CI edits, in .claude/settings.local.json through Set-AgentMode.ps1; before every Bash or PowerShell call, the command guard hook applies those asks to the command as its shell resolves it (quotes and escapes removed, joined short options split, Claude Code's wrappers stripped, paths in plain form), and asks when an argument is built only as the command runs (ADR-0077); the asks for New-KitApp, Set-AgentMode, connector and agent-config edits, and review mode's, back proposal SEC-026"
      - kind: advisory
        in: [kit, app]
        how: "the rest (ADR-0026, ADR-0035); finish-work refuses to merge a PR on a release-please-- branch, and the settings' ask rule for releases backs the ban on publishing one"
    paths: ["**"]
  - id: SEC-007
    statement: "Every ASP.NET Core app sets a fallback authorization policy that requires a signed-in user, so an endpoint needs one unless it opts out with AllowAnonymous; only endpoints that must be public opt out (health probes, the Development OpenAPI document), each with a comment saying why, and a test pins that list."
    why: "Authorization added endpoint by endpoint leaves public any endpoint that forgets it; the kit applies Microsoft's secure-by-default fallback policy (SEC-017) to every ASP.NET Core app, not only those where most endpoints need a sign-in, and keeps the list of public endpoints short, commented and tested (GAP-006). Retired 2026-11-18 (owner): Microsoft asks for the fallback policy only in a server-side app where most or all endpoints require authentication, and SEC-017 keeps that condition; its gates moved to SEC-017, and they skip in an app whose endpoints are mostly public."
    layer: owner
    basis: preference
    status: retired
    sources: ["ADR-0048", "owner, 2026-11-18"]
    scope: [web-api, blazor]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "none: retired; SEC-017's gates check the fallback policy where SEC-017 applies"
    paths: ["**/Program.cs", "**/*Endpoints*.cs", "**/*ServiceDefaults*/**", "**/*Security*.cs"]
  - id: SEC-008
    statement: "An app never stores passwords or issues its own access tokens: users sign in with an OpenID Connect provider (Microsoft Entra ID or Entra External ID unless an ADR picks another), and an HTTP API accepts its access tokens with AddJwtBearer, which checks their signature, issuer, audience and lifetime, set under Authentication:Schemes:Bearer; development uses dotnet user-jwts, whose key stays in user secrets; ASP.NET Core Identity or any other scheme needs an ADR."
    why: "Password storage and token issuing are where home-made sign-in goes wrong; the kit settles on one provider type and one JWT bearer setup (ADR-0048), on top of what Microsoft and ASVS say about creating and validating tokens (SEC-018) (GAP-006)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    when: [has-sign-in]
    sources: ["ADR-0048"]
    scope: [web-api, blazor]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: the sample's FunctionalTests send no token, and an expired, wrong-issuer and wrong-audience one, which only its key can sign, to every bookmarks endpoint and expect a 401 Problem; SEC-018, a must, hands its check of the sample's bearer handling to these tests, so they name it in their Rule traits and a failure still fails, and the no-token check names SEC-017 and API-002 too (ADR-0090 decision 13)"
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared host checks (tools/AppTests/Functional), which tests/Directory.Build.props compiles into every *.FunctionalTests project, the sample's and an app's, which lists the app's hosts and starts each in its own part of AppHost, and each check runs once for each host (ADR-0081): for each host that serves an HTTP API and signs users in (AppHost's SignsUsersIn), TokenTests sends the host's route, which needs a signed-in user there, no token, an unsigned token, the signed-in client's token with a claim added and one signed with a new key, each made from that client's own token so none needs the app's key, and expects a 401 Problem naming the Bearer scheme, while the untouched token gets through, and skips, with a reason, for a host that signs nobody in, such as a public website or a public read-only API, where it fails if the host has an authentication scheme, if any endpoint requires authorization, or if the host says most endpoints require sign-in; OpenApiDocumentTests checks that every protected operation in the OpenAPI document requires the Bearer scheme and declares 401 and 403, and that the document declares the scheme: in a host whose endpoints mostly require sign-in (AppHost's MostEndpointsRequireSignIn) every operation not on an anonymous route is protected, and in a mostly public host the operations whose endpoints require authorization; an app whose API, application, contracts or service defaults project has no such project fails TST-003's test matrix check (tools/Test-TestMatrix.ps1, ADR-0099), while a web UI host doesn't need one yet (GAP-052); these checks name no rule in a Rule trait, so they fail in every app, whatever its profile and SEC-008's strength, as the owner ruled on 2026-11-27 ('Fix gap, keep failing'; ADR-0090 decision 13)"
      - kind: advisory
        in: [app]
        how: "an expired, wrong-issuer or wrong-audience token, which need the app's key to sign, until the app's own FunctionalTests send them, as the sample's do; the OpenID Connect provider, AddJwtBearer's settings under Authentication:Schemes:Bearer and dotnet user-jwts, which code review checks"
    paths: ["**/Program.cs", "**/appsettings*.json", "**/*.csproj", "**/*Security*.cs"]
  - id: SEC-009
    statement: "Every read or change of a user's data is limited to that user's data in the query itself, in the application and data layers, not only in the endpoint; the user's id is the token's sub claim, which the fallback policy requires (unique within one issuer, so an app that trusts more than one keys on the issuer and sub together), and another user's item answers 404, as one that doesn't exist does."
    why: "An id in a URL is easy to change, and a filter in the query is a check no endpoint can skip; a 404 doesn't even confirm that someone else's id exists; the kit's design on top of what OWASP, ASVS and Microsoft say (SEC-019) (GAP-006)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    when: [has-sign-in]
    sources: ["ADR-0048"]
    scope: [web-api, blazor]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: the sample's tests check that a bookmark keeps its owner (Domain.Tests), that the repository finds and lists only the owner's rows (IntegrationTests), and that another user's bookmark is a 404, missing from the list and no conflict for the same URL, while a token whose sub is missing, blank or past 255 characters is a 403 (FunctionalTests); SEC-019, a must, hands its check of the sample to these tests, so they name it in their Rule traits and a failure still fails, and the 403 Problem check names API-002 too (ADR-0090 decision 13)"
      - kind: advisory
        in: [app]
        how: "until the app follows the sample"
    paths: ["**/*Endpoints*.cs", "**/*Repository*.cs", "**/Features/**", "**/*Domain*/**"]
  - id: SEC-010
    statement: "Every value a client sends is checked where it enters the app against what's allowed: required fields, a maximum length for every string, URI and collection, and a range for every number. A value outside those bounds gets a 400 validation problem that names the field; a domain rule's refusal is a 400 Problem (API-006); neither repeats the value. API-006 says how a Minimal API does it."
    why: "Unbounded input fills the database and memory, an easy denial of service, and an error that repeats input invites reflected injection; the kit's exact bounds and error shape on top of what OWASP says (SEC-020) (GAP-006)."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    sources: ["ADR-0048"]
    scope: [web-api, blazor]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: the sample's FunctionalTests check that a missing, blank or too-long title and a missing or too-long URL are validation problems that name the field without the value, and that a title and URL at their limits are saved; Domain.Tests check the domain's limits; SEC-020 and CRF-006, musts, hand their checks of the sample to these tests, so they name both in their Rule traits and a failure still fails, and the body validation check names API-002 too (ADR-0090 decision 13)"
      - kind: advisory
        in: [app]
        how: "until the app follows the sample"
    paths: ["**/*Contracts*/**", "**/*Endpoints*.cs", "**/*Domain*/**"]
  - id: SEC-016
    statement: "Keys that were exposed should undergo immediate revocation, and when secret scanning alerts on one, rotate the affected credential immediately; removing it from git history is time-intensive and often unnecessary once the credential is revoked. Consider detecting secrets before they're committed."
    why: "OWASP and GitHub both say to treat an exposed secret as compromised and revoke it, which is why the kit's gitleaks scan reads every commit HEAD reaches, and every push."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "ADR-0024"
    sources: ["https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html, retrieved 2026-11-17", "https://docs.github.com/en/code-security/concepts/secret-security/secret-scanning, retrieved 2026-11-17"]
    quotes:
      - source: "https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html"
        retrieved: "2026-11-17"
        text: "Keys that were exposed should undergo immediate revocation."
      - source: "https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html"
        retrieved: "2026-11-17"
        text: "Consider enabling secrets detection at the developer level to avoid checking secrets into code before commit/PR either in the IDE, as part of test-driven development, or via pre-commit hook."
      - source: "https://docs.github.com/en/code-security/concepts/secret-security/secret-scanning"
        retrieved: "2026-11-17"
        text: "When you receive an alert, rotate the affected credential immediately to prevent unauthorized access."
      - source: "https://docs.github.com/en/code-security/concepts/secret-security/secret-scanning"
        retrieved: "2026-11-17"
        text: "While you can also remove secrets from your Git history, this is time-intensive and often unnecessary if you've already revoked the credential."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that an exposed secret is revoked or rotated, and not only deleted; the gitleaks scan, configuration that AGENTS.md's hard limits hold, and GitHub's secret scanning find it"
    paths: ["**"]
  - id: SEC-017
    statement: "For a server-side app where most or all endpoints require authentication, set a fallback authorization policy that requires an authenticated user; it is secure by default and protects newly added endpoints. Apply AllowAnonymous to an endpoint that is intentionally public. ASVS 8.2.1: function-level access is restricted to consumers with explicit permissions."
    why: "The fallback policy applies to endpoints that carry no authorization metadata, so a new endpoint that forgets it isn't public by accident (GAP-006)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    when: [has-sign-in]
    sources: ["https://learn.microsoft.com/aspnet/core/security/authorization/policies?view=aspnetcore-10.0, retrieved 2026-11-17", "https://learn.microsoft.com/aspnet/core/security/authorization/secure-data?view=aspnetcore-10.0, retrieved 2026-11-17", "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x17-V8-Authorization.md, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/aspnet/core/security/authorization/policies?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "For a server-side app where most or all endpoints require authentication, set a fallback policy that requires an authenticated user. This secure-by-default approach protects newly added endpoints that don't specify authorization metadata."
      - source: "https://learn.microsoft.com/aspnet/core/security/authorization/secure-data?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Apply [AllowAnonymous] to an endpoint that is intentionally public."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x17-V8-Authorization.md"
        retrieved: "2026-11-17"
        text: "Verify that the application ensures that function-level access is restricted to consumers with explicit permissions."
    scope: [web-api, blazor]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: the sample's FunctionalTests check that every bookmarks endpoint answers 401 without a valid token"
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared host checks (tools/AppTests/Functional), which tests/Directory.Build.props compiles into every *.FunctionalTests project, the sample's and an app's, which lists the app's hosts and starts each in its own part of AppHost, and each check runs once for each host (ADR-0081): AuthorizationTests checks that the fallback policy requires a signed-in user, and that only the routes the app lists in AppHost allow anonymous callers; both skip, with a reason, for a host whose AppHost part says most of its endpoints are public (MostEndpointsRequireSignIn is false); an app whose API, application, contracts or service defaults project has no such project fails TST-003's test matrix check (tools/Test-TestMatrix.ps1, ADR-0099), while a web UI host doesn't need one yet (GAP-052); OpenApiDocumentTests' check that every protected operation needs the Bearer scheme names no rule in a Rule trait, so it fails in every app, as the owner ruled on 2026-11-27 for SEC-008's and SEC-017's shared checks (ADR-0090 decision 13)"
      - kind: advisory
        in: [kit, app]
        how: "code review checks that an app's MostEndpointsRequireSignIn answer matches its endpoints, and that each AllowAnonymous endpoint is intentionally public"
    paths: ["**/Program.cs", "**/*Endpoints*.cs", "**/*ServiceDefaults*/**", "**/*Security*.cs"]
  - id: SEC-018
    statement: "Don't generate your own access tokens or ID tokens, except for testing purposes; use OpenID Connect or an OAuth standard to create access tokens for API access, and you should not create an access token from a username and password request. JWT bearer tokens should be fully validated in an API (signature, issuer, audience and expiration), and the API should return 401 when any of them is incorrect. ASVS 9.1.1, 9.2.1 and 9.2.3 ask for the signature or MAC, validity time span and audience checks."
    why: "Self-made tokens that don't follow established standards can lead to security vulnerabilities; the API is where a token's signature, issuer, audience and lifetime are checked (GAP-006)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    when: [has-sign-in]
    sources: ["https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0, retrieved 2026-11-17", "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x18-V9-Self-contained-Tokens.md, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Don't generate your own access tokens or ID tokens, except for testing purposes."
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Use OpenID Connect 1.0 or an OAuth standard to create access tokens for API access."
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "You should NOT create an access token from a username/password request."
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "JWT bearer tokens should be fully validated in an API. The following should be validated:"
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Signature, for trust and integrity."
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Issuer claim with the expected value."
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Audience claim with the expected value."
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Token expiration."
      - source: "https://learn.microsoft.com/aspnet/core/security/authentication/configure-jwt-bearer-authentication?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "If any of these claims or values are incorrect, the API should return a 401 response."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x18-V9-Self-contained-Tokens.md"
        retrieved: "2026-11-17"
        text: "Verify that self-contained tokens are validated using their digital signature or MAC to protect against tampering before accepting the token's contents."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x18-V9-Self-contained-Tokens.md"
        retrieved: "2026-11-17"
        text: "Verify that, if a validity time span is present in the token data, the token and its content are accepted only if the verification time is within this validity time span."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x18-V9-Self-contained-Tokens.md"
        retrieved: "2026-11-17"
        text: "Verify that the service only accepts tokens which are intended for use with that service (audience)."
    scope: [web-api]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks token creation and validation against this rule; SEC-008's gate covers the sample's bearer handling; those tests name SEC-018 in their Rule traits, so a failure fails though SEC-008 is a should (ADR-0090 decision 13)"
    paths: ["**/Program.cs", "**/appsettings*.json", "**/*.csproj", "**/*Security*.cs"]
  - id: SEC-019
    statement: "Every API endpoint that receives an ID of an object and performs any action on the object should implement object-level authorization checks. Use the authorization mechanism to check that the logged-in user has access to perform the requested action on the record in every function that uses an input from the client to access a record in the database. ASVS 8.2.2 and 8.3.1: data-specific access is restricted to consumers with explicit permissions to specific data items, and authorization rules are enforced at a trusted service layer. To store information per user, use the sub or oid claim alone (with tid for routing or sharding if needed), and don't identify a user by human-readable data."
    why: "Broken object-level authorization is OWASP's top API risk, and an id in a URL is easy to change (GAP-006)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    when: [has-sign-in]
    sources: ["https://api-security.owasp.org/editions/2023/en/0xa1-broken-object-level-authorization, retrieved 2026-11-17", "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x17-V8-Authorization.md, retrieved 2026-11-17", "https://learn.microsoft.com/entra/identity-platform/id-token-claims-reference, retrieved 2026-11-17"]
    quotes:
      - source: "https://api-security.owasp.org/editions/2023/en/0xa1-broken-object-level-authorization"
        retrieved: "2026-11-17"
        text: "Every API endpoint that receives an ID of an object, and performs any action on the object, should implement object-level authorization checks."
      - source: "https://api-security.owasp.org/editions/2023/en/0xa1-broken-object-level-authorization"
        retrieved: "2026-11-17"
        text: "Use the authorization mechanism to check if the logged-in user has access to perform the requested action on the record in every function that uses an input from the client to access a record in the database."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x17-V8-Authorization.md"
        retrieved: "2026-11-17"
        text: "Verify that the application ensures that data-specific access is restricted to consumers with explicit permissions to specific data items to mitigate insecure direct object reference (IDOR) and broken object level authorization (BOLA)."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x17-V8-Authorization.md"
        retrieved: "2026-11-17"
        text: "Verify that the application enforces authorization rules at a trusted service layer and doesn't rely on controls that an untrusted consumer could manipulate, such as client-side JavaScript."
      - source: "https://learn.microsoft.com/entra/identity-platform/id-token-claims-reference"
        retrieved: "2026-11-17"
        text: "To correctly store information per-user, use sub or oid alone (which as GUIDs are unique), with tid used for routing or sharding if needed."
      - source: "https://learn.microsoft.com/entra/identity-platform/id-token-claims-reference"
        retrieved: "2026-11-17"
        text: "Your application mustn't use human-readable data to identify a user."
    scope: [web-api]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that each endpoint taking an object id checks the caller's access to it; SEC-009's gates check the sample; those tests name SEC-019 in their Rule traits, so a failure fails though SEC-009 is a should (ADR-0090 decision 13)"
    paths: ["**/*Endpoints*.cs", "**/*Repository*.cs", "**/Features/**", "**/*Domain*/**"]
  - id: SEC-020
    statement: "Define and enforce a maximum size of data on all incoming parameters and payloads, such as maximum length for strings, maximum number of elements in arrays and maximum upload file size. Add server-side validation for query string and request body parameters, especially the one that controls the number of records returned. ASVS 2.2.1 and 2.2.2: input is validated to enforce business or functional expectations for that input, which should either use positive validation against an allow list of values, patterns and ranges or compare the input to an expected structure and logical limits, and input validation is enforced at a trusted service layer."
    why: "Unbounded input is an easy denial of service (OWASP API4), and a check that only runs in the client isn't one (GAP-006)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    sources: ["https://api-security.owasp.org/editions/2023/en/0xa4-unrestricted-resource-consumption, retrieved 2026-11-17", "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x11-V2-Validation-and-Business-Logic.md, retrieved 2026-11-17"]
    quotes:
      - source: "https://api-security.owasp.org/editions/2023/en/0xa4-unrestricted-resource-consumption"
        retrieved: "2026-11-17"
        text: "Define and enforce a maximum size of data on all incoming parameters and payloads, such as maximum length for strings, maximum number of elements in arrays, and maximum upload file size (regardless of whether it is stored locally or in cloud storage)."
      - source: "https://api-security.owasp.org/editions/2023/en/0xa4-unrestricted-resource-consumption"
        retrieved: "2026-11-17"
        text: "Add proper server-side validation for query string and request body parameters, specifically the one that controls the number of records to be returned in the response."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x11-V2-Validation-and-Business-Logic.md"
        retrieved: "2026-11-17"
        text: "Verify that input is validated to enforce business or functional expectations for that input. This should either use positive validation against an allow list of values, patterns, and ranges, or be based on comparing the input to an expected structure and logical limits according to predefined rules."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x11-V2-Validation-and-Business-Logic.md"
        retrieved: "2026-11-17"
        text: "Verify that the application is designed to enforce input validation at a trusted service layer."
    scope: [web-api, blazor]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that each request type bounds every string, collection and number; SEC-010's gates check the sample; those tests name SEC-020 in their Rule traits, so a failure fails though SEC-010 is a should (ADR-0090 decision 13)"
    paths: ["**/*Contracts*/**", "**/*Endpoints*.cs", "**/*Domain*/**"]
  - id: SEC-021
    statement: "Where Kestrel is an edge server, with no reverse proxy: use host-filtering middleware, enable HTTPS redirection, rate limiting must be handled by the application, don't enable the Forwarded Headers middleware, and verify ASPNETCORE_FORWARDEDHEADERS_ENABLED isn't set in edge deployments. Behind a reverse proxy, the Forwarded Headers middleware is required; configure KnownProxies or KnownIPNetworks explicitly. For an API that doesn't accept large uploads, consider lowering the request body limit significantly. Disable Kestrel's Server header (AddServerHeader) to prevent server identification. OWASP API4: limit how often a client can interact with the API within a defined timeframe (rate limiting)."
    why: "Kestrel's defaults allow every host, any body up to 30 MB and unlimited requests, and announce the server; the checklist closes each (rules audit, owner 2026-11-12)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0, retrieved 2026-11-17", "https://api-security.owasp.org/editions/2023/en/0xa4-unrestricted-resource-consumption, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Without a reverse proxy to validate the Host header, Kestrel must do it. Use host-filtering middleware to prevent DNS rebinding and host header attacks."
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Edge servers: Enable HTTPS Redirection."
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "When Kestrel is directly accessible from the internet, it is the first line of defense:"
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Rate limiting must be handled by the application."
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Don't enable Forwarded Headers middleware."
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Verify this variable isn't set in edge deployments—check your Dockerfiles, orchestrator configs, CI/CD pipelines, and hosting platform defaults."
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "The MaxRequestBodySize default (30 MB) is chosen for compatibility with IIS defaults. For APIs that don't accept large uploads, consider lowering this significantly."
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "AddServerHeader (default true) causes Kestrel to include Server: Kestrel in every response. Disable it to prevent server identification"
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Forwarded Headers middleware is required to preserve the original client IP, scheme, and host."
      - source: "https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations?view=aspnetcore-10.0"
        retrieved: "2026-11-17"
        text: "Configure KnownProxies or KnownIPNetworks explicitly."
      - source: "https://api-security.owasp.org/editions/2023/en/0xa4-unrestricted-resource-consumption"
        retrieved: "2026-11-17"
        text: "Implement a limit on how often a client can interact with the API within a defined timeframe (rate limiting)."
    scope: [web-api, blazor]
    enforcement:
      - kind: gate
        in: [kit]
        how: "ci: the sample's FunctionalTests (HostingSecurityTests) check that a flood from one caller gets 429 with Retry-After as Problem Details, whether the caller has a valid token, no token or a forged one, that the health probes are never limited, and that a rate limit below one stops the app at startup"
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared host checks (tools/AppTests/Functional), which tests/Directory.Build.props compiles into every *.FunctionalTests project, the sample's and an app's, which lists the app's hosts and starts each in its own part of AppHost, and each check runs once for each host (ADR-0081): HostingSecurityTests checks that another host gets a 400 and that Kestrel sends no Server header; an app whose API, application, contracts or service defaults project has no such project fails TST-003's test matrix check (tools/Test-TestMatrix.ps1, ADR-0099), while a web UI host doesn't need one yet (GAP-052)"
      - kind: advisory
        in: [app]
        how: "the rate limit, whose settings are the app's own, until its own FunctionalTests check it, as the sample's do"
      - kind: advisory
        in: [kit, app]
        how: "the plan names where the app is hosted, and code review checks the rest for that hosting: AllowedHosts set to the deployment's hosts, including the Host header its probes send, HTTPS redirection at the edge, forwarded headers with KnownProxies or KnownIPNetworks behind a proxy, and no ASPNETCORE_FORWARDEDHEADERS_ENABLED in an edge deployment's Dockerfile or configuration"
    paths: ["**/Program.cs", "**/appsettings*.json", "**/*Hosting*.cs", "**/Dockerfile"]
  - id: SEC-022
    statement: "Most applications should strive for OWASP ASVS Level 2; Level 1 contains the minimum requirements to consider when securing an application and is a critical starting point."
    why: "ASVS is OWASP's open standard of security requirements for web apps and web services; its levels say how deep to verify (rules audit, owner 2026-11-12)."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    ratified: "owner, 2026-11-12"
    sources: ["https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x03-What-is-the-ASVS.md, retrieved 2026-11-17"]
    quotes:
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x03-What-is-the-ASVS.md"
        retrieved: "2026-11-17"
        text: "Most applications should be striving to achieve this level of security."
      - source: "https://github.com/OWASP/ASVS/blob/v5.0.0/5.0/en/0x03-What-is-the-ASVS.md"
        retrieved: "2026-11-17"
        text: "This level contains the minimum requirements to consider when securing an application and represents a critical starting point."
    scope: [web-api, blazor]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "the plan-checklist skill's security heading and the reviewer's plan review check that the threat model names the ASVS level and chapters"
    paths: ["**"]
  - id: SEC-023
    statement: "When an API endpoint exposes an object, always make sure the user should have access to each property you expose: avoid generic serialization methods and cherry-pick the properties to return, avoid (if possible) functions that automatically bind client input to objects, allow changes only to the properties the client should update, and keep returned data structures to the bare minimum."
    why: "OWASP API3, broken object property level authorization: an API that returns whole objects exposes every property they gain, and one that binds whole objects accepts every property a client sends (rules audit, owner 2026-11-12)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-12"
    sources: ["https://api-security.owasp.org/editions/2023/en/0xa3-broken-object-property-level-authorization, retrieved 2026-11-17"]
    quotes:
      - source: "https://api-security.owasp.org/editions/2023/en/0xa3-broken-object-property-level-authorization"
        retrieved: "2026-11-17"
        text: "When exposing an object using an API endpoint, always make sure that the user should have access to the object's properties you expose."
      - source: "https://api-security.owasp.org/editions/2023/en/0xa3-broken-object-property-level-authorization"
        retrieved: "2026-11-17"
        text: "Avoid using generic methods such as to_json() and to_string(). Instead, cherry-pick specific object properties you specifically want to return."
      - source: "https://api-security.owasp.org/editions/2023/en/0xa3-broken-object-property-level-authorization"
        retrieved: "2026-11-17"
        text: "If possible, avoid using functions that automatically bind a client's input into code variables, internal objects, or object properties (\"Mass Assignment\")."
      - source: "https://api-security.owasp.org/editions/2023/en/0xa3-broken-object-property-level-authorization"
        retrieved: "2026-11-17"
        text: "Allow changes only to the object's properties that should be updated by the client."
      - source: "https://api-security.owasp.org/editions/2023/en/0xa3-broken-object-property-level-authorization"
        retrieved: "2026-11-17"
        text: "Keep returned data structures to the bare minimum, according to the business/functional requirements for the endpoint."
    scope: [web-api]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared tests (tools/AppTests), which tests/Directory.Build.props compiles into every *.FunctionalTests and *.Architecture.Tests project, the sample's and an app's (ADR-0081): the host check ContractTypeTests' TheEndpointsAcceptAndReturnOnlyContractsTypes checks that no endpoint the OpenAPI document describes binds a body to, or answers with, anything but a Contracts type or a plain .NET type, so no domain entity is bound from client input or serialized whole, and the architecture test EndpointTests that no endpoint class depends on a domain type; both name this rule in their Rule traits beside proposal SEC-013's, so a failure fails"
      - kind: advisory
        in: [kit, app]
        how: "code review checks the properties each endpoint returns and accepts, including an endpoint left out of the OpenAPI document (ExcludeFromDescription) or one that declares a success without a type and still answers with a body"
    paths: ["**/*Endpoints*.cs", "**/*Contracts*/**"]
  - id: SEC-024
    statement: "Don't use binary formatters; applications should stop using BinaryFormatter as soon as possible, even if they believe the data they're processing to be trustworthy. If you disable a security analyzer rule, you should clearly mark the reason in code and also inform the designated security officer for your development project."
    why: "BinaryFormatter is insecure and can't be made secure; a disabled security rule should leave a trail (Secure Coding Guidelines pass, 2026-11-15)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/standard/security/secure-coding-guidelines, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/security-warnings, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/serialization/binaryformatter-security-guide, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/standard/security/secure-coding-guidelines"
        retrieved: "2026-11-17"
        text: "Do not use binary formatters."
      - source: "https://learn.microsoft.com/dotnet/standard/serialization/binaryformatter-security-guide"
        retrieved: "2026-11-17"
        text: "Applications should stop using BinaryFormatter as soon as possible, even if they believe the data they're processing to be trustworthy."
      - source: "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/security-warnings"
        retrieved: "2026-11-17"
        text: "If you disable any of these rules, you should clearly mark the reason in code and also inform the designated security officer for your development project."
    scope: core
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "build: SYSLIB0011, BinaryFormatter's obsoletion, is a warning, which STY-004 makes an error; tools/tests/BuildConfig.Tests.ps1 has a failing fixture for it"
      - kind: advisory
        in: [kit, app]
        how: "code review checks for binary formatters and that a suppressed security rule names its reason; the taint rules (CA3001 to CA3012) see only some paths, such as not a request value passed through a minimal API lambda, which code review and CodeQL cover"
    paths: ["**/*.cs", "BannedSymbols.txt"]
  - id: SEC-025
    statement: "To use padded CBC block ciphers safely, you must combine them with an HMAC or other data integrity check that you validate with a constant time comparison before decrypting. User input should be treated with the same precautions as malicious code calling your code with strange parameters."
    why: "Unauthenticated CBC leaks plaintext through padding oracles, and user input is a gateway for bad data into other code (Secure Coding Guidelines pass, 2026-11-15)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    ratified: "owner, 2026-11-12"
    sources: ["https://learn.microsoft.com/dotnet/standard/security/vulnerabilities-cbc-mode, retrieved 2026-11-17", "https://learn.microsoft.com/dotnet/standard/security/security-and-user-input, retrieved 2026-11-17"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/standard/security/vulnerabilities-cbc-mode"
        retrieved: "2026-11-17"
        text: "to use padded CBC block ciphers safely, you must combine them with an HMAC (or another data integrity check) that you validate using a constant time comparison before trying to decrypt the data."
      - source: "https://learn.microsoft.com/dotnet/standard/security/security-and-user-input"
        retrieved: "2026-11-17"
        text: "User data, which is any kind of input (data from a Web request or URL, input to controls of a Microsoft Windows Forms application, and so on), can adversely influence code because often that data is used directly as parameters to call other code. This situation is analogous to malicious code calling your code with strange parameters, and the same precautions should be taken."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks cryptography and deserialization against this rule: no unauthenticated CBC, and input from outside the app, deserialized data included, treated as untrusted; this rule's wording gates nothing beyond code review, and the security analyzers STY-004 fails the build on gate what a tool can see"
    paths: ["**/*.cs"]
  - id: SEC-027
    statement: "Projects that use Web APIs should either not listen on HTTP, or close the connection with status code 400 (Bad Request) and not serve the request. For production ASP.NET Core web apps, the recommended approach includes sending HSTS headers to clients with the HSTS middleware (UseHsts); UseHsts isn't recommended in development, because browsers cache HSTS settings."
    why: "An API client may not follow a redirect from HTTP to HTTPS and can send data over plain HTTP, and HSTS tells a browser to reach the site over HTTPS only. This is the part of SEC-011 (now a proposal) that Microsoft's Enforce HTTPS page states (2026-11-29)."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/aspnet/core/security/enforcing-ssl?view=aspnetcore-10.0, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/aspnet/core/security/enforcing-ssl?view=aspnetcore-10.0"
        retrieved: "2026-11-29"
        text: "Projects that use Web APIs should either:"
      - source: "https://learn.microsoft.com/aspnet/core/security/enforcing-ssl?view=aspnetcore-10.0"
        retrieved: "2026-11-29"
        text: "Not listen on HTTP."
      - source: "https://learn.microsoft.com/aspnet/core/security/enforcing-ssl?view=aspnetcore-10.0"
        retrieved: "2026-11-29"
        text: "Close the connection with status code 400 (Bad Request) and not serve the request."
      - source: "https://learn.microsoft.com/aspnet/core/security/enforcing-ssl?view=aspnetcore-10.0"
        retrieved: "2026-11-29"
        text: "For production ASP.NET Core web apps, the following approach is recommended:"
      - source: "https://learn.microsoft.com/aspnet/core/security/enforcing-ssl?view=aspnetcore-10.0"
        retrieved: "2026-11-29"
        text: "To send HSTS headers to clients, use HSTS middleware via the UseHsts method."
      - source: "https://learn.microsoft.com/aspnet/core/security/enforcing-ssl?view=aspnetcore-10.0"
        retrieved: "2026-11-29"
        text: "UseHsts isn't recommended in development because the HSTS settings are highly cacheable by browsers."
    scope: [web-api, blazor]
    enforcement:
      - kind: gate
        in: [kit, app]
        how: "ci: the kit's shared host checks (tools/AppTests/Functional), which tests/Directory.Build.props compiles into every *.FunctionalTests project, the sample's and an app's (ADR-0081): HostingSecurityTests checks that an HTTPS response carries HSTS in Production; while this rule is a should, a failure is a warning (its Rule trait, beside proposal SEC-011's, Test-TestReport.ps1, ADR-0090 decision 13)"
      - kind: advisory
        in: [kit, app]
        how: "code review checks that an API host listens on no plain-HTTP port, or answers plain HTTP with 400, and that UseHsts runs outside Development"
    paths: ["**/Program.cs", "**/appsettings*.json", "**/*Hosting*.cs", "**/Dockerfile"]
  - id: SEC-028
    statement: "Don't use insecure randomness: if you need an unpredictable value for security, use a cryptographically strong random number generator like RandomNumberGenerator."
    why: "A cryptographically weak pseudo-random number generator may let an attacker predict a security-sensitive value. This is the part of SEC-015 (now a proposal) that Microsoft's CA5394 page states (2026-11-29)."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5394, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5394"
        retrieved: "2026-11-29"
        text: "Do not use insecure randomness"
      - source: "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5394"
        retrieved: "2026-11-29"
        text: "If you need an unpredictable value for security, use a cryptographically strong random number generator like System.Security.Cryptography.RandomNumberGenerator or System.Security.Cryptography.RNGCryptoServiceProvider."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks that a security-sensitive random value comes from RandomNumberGenerator; CA5394 already fails the build, since AnalysisLevel latest-all turns it on and STY-004 makes warnings errors"
    paths: ["**/*.cs"]
  - id: SEC-029
    statement: "When instantiating an Rfc2898DeriveBytes object (PBKDF2), you should specify a hash algorithm of SHA256 or higher."
    why: "Rfc2898DeriveBytes defaults to SHA1, and MD5 and SHA1 are vulnerable to collisions. This is the part of SEC-015 (now a proposal) that Microsoft's CA5379 page states (2026-11-29)."
    layer: outside
    basis: authority
    status: accepted
    strength: should
    sources: ["https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5379, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5379"
        retrieved: "2026-11-29"
        text: "When instantiating an Rfc2898DeriveBytes object, you should specify a hash algorithm of SHA256 or higher."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks the hash algorithm of each Rfc2898DeriveBytes; CA5379 already fails the build, since AnalysisLevel latest-all turns it on and STY-004 makes warnings errors"
    paths: ["**/*.cs"]
  - id: SEC-030
    statement: "Don't use a weak key derivation function with an insufficient iteration count: set the Rfc2898DeriveBytes iteration count to 100,000 or more before calling GetBytes."
    why: "A higher iteration count helps against dictionary attacks that try to guess the derived key. This is the part of SEC-015 (now a proposal) that Microsoft's CA5387 page states (2026-11-29), where the kit had said only a high count."
    layer: outside
    basis: authority
    status: accepted
    strength: must
    sources: ["https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5387, retrieved 2026-11-29"]
    quotes:
      - source: "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5387"
        retrieved: "2026-11-29"
        text: "Do not use weak key derivation function with insufficient iteration count"
      - source: "https://learn.microsoft.com/dotnet/fundamentals/code-analysis/quality-rules/ca5387"
        retrieved: "2026-11-29"
        text: "Set the iteration count greater than or equal with 100,000 before calling GetBytes."
    scope: core
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "code review checks the iteration count of each Rfc2898DeriveBytes; CA5387 already fails the build, since AnalysisLevel latest-all turns it on and STY-004 makes warnings errors"
    paths: ["**/*.cs"]
---

# Security

Whose rules win, a developer's own preferences included, is in `AGENTS.md` ("Whose rules win", ADR-0090 decision 16). GitHub secret scanning isn't available on private repos owned by a personal account, so CI's gitleaks scan is the protection on every repo: every commit HEAD reaches, on every pull request and on every push to any branch or tag (ADR-0024, ADR-0027). It finds a secret after it's pushed, so a finding means rotating the secret. The kit itself is public (ADR-0031), where GitHub's secret scanning also runs for free.

## Sign-in, access and input (SEC-008 to SEC-010, SEC-017 to SEC-020)

Every app gets these defaults (GAP-006, ADR-0048). The reference is the sample's API, `sample/src/Bookmarks.Api`.

- **Sign-in (SEC-008):** `builder.Services.AddAuthentication().AddJwtBearer(options => options.MapInboundClaims = false)`, with its settings under `Authentication:Schemes:Bearer` in configuration: `Authority` and `ValidAudiences` for the app's Entra ID tenant in production, `ValidIssuer` and `ValidAudiences` for `dotnet user-jwts` in `appsettings.Development.json`. Turning off `MapInboundClaims` keeps the token's own claim names, so `sub` stays `sub`. Setting up the Entra tenant and app registration is the owner's step, and the only one with an account behind it.
- **Locally:** `dotnet user-jwts create --project <the Api project>` prints a token for you; send it as `Authorization: Bearer <token>`. The tool keeps its signing key in your user secrets, never in the repo (ASP-002).
- **Everything needs a signed-in user (SEC-017), in an app where most or all endpoints do, as the sample's:** `AddAuthorizationBuilder().SetFallbackPolicy(...)` with `RequireAuthenticatedUser()` and a `RequireAssertion` that `sub` is neither blank nor longer than an owner id may be (`RequireClaim` only checks that it's there). Call `UseAuthentication()` and `UseAuthorization()` before `MapDefaultEndpoints()`, whose output cache must come after them. The health endpoints and the Development OpenAPI document call `AllowAnonymous()`; nothing else does, and a test pins that list. The app says which kind it is in its part of the shared host checks' `AppHost` (`MostEndpointsRequireSignIn`); in an app whose endpoints are mostly public, such as a public website, the authorization checks skip.
- **Each user's own data (SEC-009):** an endpoint reads the caller's id from `sub` and passes it down; the repository filters every query by it. Another user's item is a 404. An app with shared data (teams, sharing) writes its own policy in an ADR, with resource-based authorization (`IAuthorizationService`).
- **Bounded input (SEC-010):** every request type has `[Required]`, `[MaxLength]`, `[Range]` or a custom `ValidationAttribute` on each property; API-006 has the details. The limits live in the domain (the sample's `Bookmark.MaxTitleLength`), the EF model uses them, and the tests check the contract against them at both edges.
- **Tests:** the sample's FunctionalTests issue real RS256 tokens with a key made in memory per run (`TestTokens`), and the app's own JWT bearer handler checks them, trusting only that key. Microsoft's integration-testing guide also shows a mocked handler (`TestAuthHandler`); the kit doesn't use it, because it can't show that the issuer, audience or lifetime are checked.

## Hosting (SEC-021 to SEC-023, SEC-027)

The sample applies Microsoft's [Kestrel production security checklist](https://learn.microsoft.com/aspnet/core/fundamentals/servers/kestrel/security-considerations) in `ApiHostingExtensions.cs` and `Program.cs`:

- **Host filtering.** `AllowedHosts` is `localhost` in `appsettings.json` and `*` in Development. A deployment sets it to its own host names, and to the Host header its probes send: a platform that probes by pod IP gets a 400 otherwise.
- **HTTPS and HSTS.** At the edge, Kestrel terminates TLS and listens on no plain-HTTP port; behind a proxy, the proxy terminates TLS and Kestrel trusts its forwarded headers only from `KnownProxies`. `UseHsts` runs outside Development, and leaves localhost out.
- **Rate limit.** One token bucket per caller: a signed-in user by their `sub` claim, anyone else by IP address. `RateLimiting:BurstLimit` (default 100) and `RateLimiting:RequestsPerSecond` (default 50) set it; the defaults let the CI load test (ten users on one token, about 40 requests a second) through, so an app sets its own from its traffic. A value below 1 stops the app at startup. The limiter runs after authentication and before authorization, so a caller with no token, or a forged one, is limited too. An answer over the limit is 429 Problem Details with `Retry-After`. The health endpoints opt out, since a platform's probes come from one address.
- **CORS.** None: the sample's API isn't called from a browser on another origin. An app that is names its origins.
- **Request body and Server header.** Kestrel reads at most 64 KB and sends no `Server` header.
- **Contracts only (proposal SEC-013).** An ArchUnitNET test fails if an endpoint type uses a domain type, and a contract test fails if the OpenAPI document describes any type but a Contracts type or Problem Details.

## Pending ratification

SEC-007 to SEC-010 were added in auto mode (ADR-0035), and so were SEC-017 to SEC-020, the parts of them that Microsoft, OWASP and ASVS pages state; the kit's are `should` until you make one a `must`, and the pages' have their strength (ADR-0090), except SEC-007, which the owner retired on 2026-11-18: it asked for a fallback policy in every ASP.NET Core app, where Microsoft asks for one only where most or all endpoints require authentication (SEC-017). On 2026-11-29 the owner's policy (ADR-0090 decision 17) kept only the parts of SEC-001 to SEC-006 and SEC-011 to SEC-015 in his own words or adopted by his own answer: SEC-003 keeps them, SEC-001 he adopted on 2026-11-30, and SEC-002, SEC-004 to SEC-006 and SEC-011 to SEC-015 are agents' proposals in `docs/proposals/security.md`, with SEC-026 for the rest of SEC-003's old asks. Where they restated a page, the quoted rule holds it: SEC-021 to SEC-025, ASP-002 for secrets in files, CS-031 for DTDs, and SEC-027 to SEC-030, sourced that day from Microsoft's Enforce HTTPS page and the CA5394, CA5379 and CA5387 pages. The secret scans and the deny rules for secret files stay as configuration, which AGENTS.md's hard limits hold, and the license check still runs in CI and fails a disallowed license, though no rule in force holds it now.
