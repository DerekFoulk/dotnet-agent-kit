#Requires -Version 7.6
<#
.SYNOPSIS
    Fails when any kit rule lacks a traceable source or an enforcement entry (brief §7, checkpoint §2).

.DESCRIPTION
    Reads the YAML front matter of every docs/standards/*.md file. Each rule needs id, statement, layer,
    basis, status, sources and enforcement. Each source is "owner, YYYY-MM-DD", "ADR-NNNN" (an existing file
    in docs/adr) or "<URL>, retrieved YYYY-MM-DD". Basis 'authority' needs a URL source and 'preference' an
    owner or ADR source. Enforcement is a list of parts, each with kind (gate or advisory), in (kit, app or
    both) and how (ADR-0063). Ids are unique.
    ADR-0082: an authority rule cites pages only (URLs), has layer outside, and stores quotes: for each
    cited page, the page's own words with that source's URL and retrieval date, one contiguous passage each. A
    preference, a kit default, has layer owner. There is no floor layer (ADR-0090 decision 16). Every rule in force names its scope: core, or app types from app-types.yml in
    the same folder (never every one; ADR-0084).
    ADR-0090: every rule in force has a strength, must, should or consider. An authority must needs a must-word in a
    quote, and a kit (preference) must needs ratified, the owner's move to must, or an origin (decision 17): each part
    the owner's own words, or an agent's part with when and where he approved it. Agents' proposals in docs/proposals
    are checked too: a strength from their wording, an origin, no enforcement, and an id no rule uses.
    ADR-0103: an agent rule (basis 'agent', how an AI agent behaves) is checked like a kit default, sits only in
    agent-rules.md, which holds nothing else, and always has an origin.
    Exit code: 0 when every rule is traceable, otherwise 1.

.EXAMPLE
    ./tools/Test-RuleSources.ps1
#>
[CmdletBinding()]
param(
    [string] $StandardsPath,
    [string] $AdrPath,
    [string] $ProposalsPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Not '#Requires -Modules': in PowerShell 7.6.9, a module loaded that way turns the script's 'exit 1' into 0
# when run with -File, which would make this check pass in CI no matter what it finds.
Import-Module -Name 'powershell-yaml' -MinimumVersion '0.4.12'
Import-Module -Name (Join-Path $PSScriptRoot 'KitFrontMatter.psm1') -Force

$script:RequiredFields = 'id', 'statement', 'layer', 'basis', 'status', 'sources', 'enforcement'
$script:AllowedValues = [ordered]@{
    # ADR-0090 decision 16 (the owner, 2026-11-29): owner is the kit's defaults, outside the quoted authorities; no floor.
    layer  = 'owner', 'outside'
    # ADR-0103: an agent rule (how an AI agent behaves) is the owner's too, ranked with the kit defaults.
    basis  = 'authority', 'preference', 'agent'
    # ADR-0090: strength replaces 'proposed'; a rule is in force (accepted) or retired.
    status = 'accepted', 'retired'
}
# ADR-0063: each enforcement part is a gate (a tool fails the change) or advisory (a person or code review
# checks it), and says where it applies: in the kit, in apps, or both.
$script:PartKinds = 'gate', 'advisory'
$script:PartPlaces = 'kit', 'app'

# The problems with a rule's enforcement: it must be a list of parts, each with a known kind, at least one known
# place, and a non-empty 'how' (for an advisory part, the reason no tool checks it).
function Get-EnforcementProblem {
    param([Parameter(Mandatory)] [AllowNull()] [object] $Enforcement)

    # A dictionary is enumerable too, so a single part written without its list must be caught first.
    if ($Enforcement -is [string] -or $Enforcement -is [System.Collections.IDictionary] -or
        $Enforcement -isnot [System.Collections.IEnumerable]) {
        return "enforcement must be a list of parts, each with kind, in and how (ADR-0063)"
    }
    foreach ($part in @($Enforcement)) {
        if ($part -isnot [System.Collections.IDictionary]) {
            "enforcement part '$part' must have kind, in and how"
            continue
        }
        if (-not $part.Contains('kind') -or -not (Test-Present $part['kind'])) {
            "an enforcement part has no kind"
        }
        elseif ("$($part['kind'])" -notin $script:PartKinds) {
            "enforcement part kind '$($part['kind'])' must be one of: $($script:PartKinds -join ', ')"
        }
        $places = @()
        if ($part.Contains('in') -and $part['in'] -is [string]) {
            "enforcement part in '$($part['in'])' must be a list, such as [kit] or [kit, app]"
        }
        else {
            if ($part.Contains('in')) { $places = @($part['in'] | Where-Object { Test-Present $_ }) }
            if (-not $places) { "an enforcement part has no 'in' (kit, app or both)" }
        }
        foreach ($place in $places) {
            if ("$place" -notin $script:PartPlaces) {
                "enforcement part in '$place' must be one of: $($script:PartPlaces -join ', ')"
            }
        }
        if (-not $part.Contains('how') -or "$($part['how'])" -notmatch '\S') {
            "an enforcement part has no 'how'"
        }
    }
}

# ADR-0063: an authority's rule cites the authority by URL; a preference cites the owner or the ADR he accepted.
function Get-BasisProblem {
    param([string] $Basis, [object[]] $Sources)

    $sources = @($Sources | ForEach-Object { "$_" })
    if ($Basis -eq 'authority' -and -not ($sources -match '^https?://')) {
        return "basis 'authority' needs a URL source for the authority"
    }
    # ADR-0082: an authority rule says only what its pages say. An owner's decision or an ADR among its sources means
    # part of it is the kit's, which is a preference rule of its own; the owner accepting the rule is 'ratified'.
    if ($Basis -eq 'authority') {
        foreach ($source in @($sources | Where-Object { $_ -match '^(owner, |ADR-\d{4}$)' })) {
            "basis 'authority' cites pages only, not '$source': split what the owner or ADR adds into a preference rule, or move the owner's acceptance to ratified (ADR-0082)"
        }
    }
    if ($Basis -in 'preference', 'agent' -and -not ($sources -match '^(owner, |ADR-\d{4}$)')) {
        return "basis '$Basis' needs an 'owner, YYYY-MM-DD' or ADR source"
    }
}

# ADR-0090: how strongly a rule applies, from its source's words. A gate on a must rule fails, on a should rule warns,
# and a consider rule is advice only.
$script:Strengths = 'must', 'should', 'consider'
# The words that let an authority rule be a must: the one list of them (ADR-0090's table, with the build's additions
# SHALL, REQUIRED, "required" and an instruction's "always", the opposite of "never"). The capitals of RFC 2119 and the
# Framework Design Guidelines count only in capitals, so a plain "do" doesn't. A must-word in a descriptive clause
# still passes: this check only stops a must that no quote supports, and code review judges the rest.
$script:MustWords = '(?-i:\bDO\b|\bMUST\b|\bSHALL\b|\bREQUIRED\b)|(?i:\bmust(n''t)?\b|\bshall\b|\brequired\b|\bnever\b|\bdo not\b|\bdon''t\b|\bverify that\b|\balways\b)'

function Get-StrengthProblem {
    param([Parameter(Mandatory)] [System.Collections.IDictionary] $Rule)

    if ("$($Rule['status'])" -eq 'retired') { return }
    if (-not $Rule.Contains('strength') -or -not (Test-Present $Rule['strength'])) {
        return "is missing 'strength': must, should or consider, from its source's words (ADR-0090)"
    }
    $strength = "$($Rule['strength'])"
    if ($strength -cnotin $script:Strengths) {
        return "strength '$strength' must be one of: $($script:Strengths -join ', ') (ADR-0090)"
    }
    if ($strength -ceq 'consider') {
        $gates = @(@($(if ($Rule.Contains('enforcement')) { $Rule['enforcement'] })) | Where-Object { $_ -is [System.Collections.IDictionary] -and "$($_['kind'])" -eq 'gate' })
        if ($gates) {
            "strength 'consider' is advice, so it can't have a gate: make the part advisory, or the rule should or must if its source's words say so (ADR-0090)"
        }
    }
    if ($strength -ceq 'must' -and "$($Rule['basis'])" -eq 'authority') {
        $texts = @(@($(if ($Rule.Contains('quotes')) { $Rule['quotes'] })) | Where-Object { $_ -is [System.Collections.IDictionary] } | ForEach-Object { "$($_['text'])" })
        if (-not @($texts | Where-Object { $_ -match $script:MustWords }).Count) {
            "strength 'must', but no quote holds a must-word (DO, DO NOT, MUST, SHALL, REQUIRED, must, never, don't, Verify that, always): the page's own strength stands, should or consider, and a kit rule says what the kit adds (ADR-0090)"
        }
    }
}

# ADR-0082: layer says whose rule it is. An authority's rule is the outside layer and a preference is the kit's default,
# the owner layer (ADR-0090 decision 16).
$script:LayersForBasis = @{ authority = @('outside'); preference = @('owner'); agent = @('owner') }
# ADR-0103: the agent rules' own file, beside the topic files.
$script:AgentRulesFile = 'agent-rules.md'

# ADR-0090 decision 17: a kit default says where each of its parts came from. An owner part quotes his words and says
# when and where ("YYYY-MM-DD, where"), on a day one of the rule's 'owner, YYYY-MM-DD' sources names (CRF-003); an agent
# part says when and where he adopted it, and quotes his adopting words. The owner, 2026-11-29: approving or merging a
# pull request, or a blanket answer, isn't adopting a rule, so an agent part without his words is a proposal instead.
function Get-OriginProblem {
    param([Parameter(Mandatory)] [System.Collections.IDictionary] $Rule)

    if (-not $Rule.Contains('origin')) { return }
    $origin = $Rule['origin']
    if ($origin -is [string] -or $origin -is [System.Collections.IDictionary] -or $origin -isnot [System.Collections.IEnumerable]) {
        return "origin must be a list of parts, each with part, by (owner or agent), and words and said, or approved (ADR-0090 decision 17)"
    }
    $ownerDays = @(@($(if ($Rule.Contains('sources')) { $Rule['sources'] })) | ForEach-Object { "$_" } | Where-Object { $_ -match '^owner, (\S+)$' } | ForEach-Object { $_ -replace '^owner, ', '' })
    foreach ($part in @($origin)) {
        if ($part -isnot [System.Collections.IDictionary]) {
            "origin part '$part' must have part, by, and words and said, or approved"
            continue
        }
        if ("$($part['part'])" -notmatch '\S') { "an origin part has no 'part': what this part of the rule says" }
        $by = "$($part['by'])"
        $words = "$($part['words'])" -match '\S'
        if ($by -ceq 'owner') {
            if (-not $words) { "an owner part has no 'words': the owner's own words, verbatim" }
            $said = "$($part['said'])"
            if ($said -notmatch '\S') { "an owner part has no 'said': when and where he said it, as 'YYYY-MM-DD, where'" }
            elseif ($said -notmatch '^(\S+), \S' -or -not (Test-IsoDate $Matches[1])) { "an owner part's said '$said' must read 'YYYY-MM-DD, where'" }
            elseif ($Matches[1] -notin $ownerDays) { "an owner part is said $($Matches[1]), but no 'owner, $($Matches[1])' is among the rule's sources" }
        }
        elseif ($by -ceq 'agent') {
            $approved = "$($part['approved'])"
            if ($approved -notmatch '\S') { "an agent part has no 'approved': when and where the owner approved it, as 'YYYY-MM-DD, where'" }
            elseif ($approved -notmatch '^(\S+), \S' -or -not (Test-IsoDate $Matches[1])) { "an agent part's approved '$approved' must read 'YYYY-MM-DD, where'" }
            elseif (-not $words) {
                "an agent part has no 'words': the owner's own words adopting this part; approving or merging a pull request, or a blanket answer, isn't adopting it, so without them the part is a proposal (docs/proposals/, ADR-0090 decision 17)"
            }
        }
        else { "an origin part is by '$by', which must be owner or agent" }
    }
}

function Get-RatifiedProblem {
    param([Parameter(Mandatory)] [System.Collections.IDictionary] $Rule, [Parameter(Mandatory)] [string] $AdrPath)

    $hasRatified = $Rule.Contains('ratified') -and "$($Rule['ratified'])" -match '\S'
    # ADR-0090 decision 17: a traced origin records the owner's approval, so it stands in for ratified.
    $hasOrigin = $Rule.Contains('origin') -and (Test-Present $Rule['origin'])
    if (-not $hasRatified -and $hasOrigin) { return }
    if (-not $hasRatified) {
        # ADR-0090: an agent can add a kit rule at should, and only the owner moves one to must.
        if ("$($Rule['basis'])" -in 'preference', 'agent' -and "$($Rule['strength'])" -ceq 'must' -and "$($Rule['status'])" -ne 'retired') {
            "a kit rule at strength must needs ratified: 'owner, YYYY-MM-DD' or 'ADR-NNNN', the owner's move to must, or an origin with his words or approval (ADR-0090 decision 17)"
        }
        return
    }
    $ratified = "$($Rule['ratified'])"
    # ADR-0090 decision 17: every carried-over rule's origin is traced, so its marker no longer stands in for one.
    if ($ratified -ceq 'ADR-0090' -and "$($Rule['status'])" -ne 'retired') {
        return "ratified: ADR-0090 marked a rule whose origin wasn't traced yet; give its origin instead (ADR-0090 decision 17)"
    }
    if ($ratified -notmatch '^(owner\b|ADR-\d{4}$)') {
        return "ratified '$ratified' must read 'owner, YYYY-MM-DD' or 'ADR-NNNN'"
    }
    # The same form as an owner or ADR source: a real date, or an ADR that exists.
    $problem = Get-SourceProblem -Source $ratified -AdrPath $AdrPath
    if ($problem) { "ratified: $problem" }
}

# ADR-0082: a quote is the page's own words, with the page and the day they were read, so the rule can be compared
# with them.
function Get-QuoteProblem {
    param([Parameter(Mandatory)] [System.Collections.IDictionary] $Rule)

    # Not "$quotes = if (...)": an if statement's output is enumerated, so a one-quote list would become the quote.
    $quotes = $null
    if ($Rule.Contains('quotes')) { $quotes = $Rule['quotes'] }
    $isAuthority = "$($Rule['basis'])" -eq 'authority' -and "$($Rule['status'])" -ne 'retired'
    if (-not (Test-Present $quotes)) {
        if ($isAuthority) { "basis 'authority' needs quotes: the sentence on each cited page that says what the rule says (ADR-0082)" }
        return
    }
    if ($quotes -is [string] -or $quotes -is [System.Collections.IDictionary]) {
        return "quotes must be a list, each quote with source, retrieved and text"
    }
    # The rule's URL sources, each with its retrieval date: a quote names one of them and the same date, so the
    # page and the day live in sources and the quote is checked against them (CRF-003).
    $cited = [ordered]@{}
    foreach ($source in @($(if ($Rule.Contains('sources')) { $Rule['sources'] }))) {
        if ("$source" -match '^(https?://\S+), retrieved (\S+)$') { $cited[$Matches[1]] = $Matches[2] }
    }
    $quoted = [System.Collections.Generic.HashSet[string]]::new()
    foreach ($quote in @($quotes)) {
        if ($quote -isnot [System.Collections.IDictionary]) {
            "quote '$quote' must have source, retrieved and text"
            continue
        }
        foreach ($field in 'source', 'retrieved', 'text') {
            if (-not $quote.Contains($field) -or "$($quote[$field])" -notmatch '\S') {
                "a quote has no '$field'"
            }
        }
        $retrieved = if ($quote.Contains('retrieved')) { ConvertTo-DateText $quote['retrieved'] } else { '' }
        if ($retrieved -match '\S' -and -not (Test-IsoDate $retrieved)) {
            "quote retrieved '$retrieved' must be a date, YYYY-MM-DD"
        }
        $page = if ($quote.Contains('source')) { "$($quote['source'])" } else { '' }
        if ($page -match '\S') {
            if (-not $cited.Contains($page)) {
                "a quote's source '$page' is not one of the rule's sources (write it as the source is written, without ', retrieved')"
            }
            else {
                [void] $quoted.Add($page)
                if ((Test-IsoDate $retrieved) -and $retrieved -ne $cited[$page]) {
                    "a quote of $page says retrieved $retrieved, but its source says $($cited[$page])"
                }
            }
        }
        # One contiguous passage, so the scheduled re-read (ADR-0083) can find it on the page as written. An ellipsis that
        # stands for left-out words stands alone or in brackets; dots inside the page's code, as in Task.Run(...), stay.
        if ($quote.Contains('text') -and "$($quote['text'])" -match '\[(\.\.\.|…)\]|(^|\s)(\.\.\.|…)(\s|$)') {
            "a quote of $page has an ellipsis: store one contiguous passage, and another quote for another passage"
        }
    }
    if ($isAuthority) {
        foreach ($page in $cited.Keys) {
            if (-not $quoted.Contains($page)) { "the rule cites $page but has no quote from it" }
        }
    }
}

# ADR-0084: the app types a rule's scope can name, from docs/standards/app-types.yml, the one list of them. Returns
# the ids, and the file's problems as messages.
function Read-AppType {
    param([Parameter(Mandatory)] [string] $StandardsPath)

    $path = Join-Path $StandardsPath 'app-types.yml'
    $result = [pscustomobject]@{ Ids = [System.Collections.Generic.List[string]]::new(); Problems = [System.Collections.Generic.List[string]]::new() }
    if (-not (Test-Path -LiteralPath $path)) {
        $result.Problems.Add("app-types.yml is missing from $StandardsPath; it lists the app types a rule's scope names (ADR-0084)")
        return $result
    }
    $yaml = ConvertFrom-Yaml -Yaml (Get-Content -LiteralPath $path -Raw)
    $types = $null
    if ($yaml -is [System.Collections.IDictionary] -and $yaml.Contains('types')) { $types = $yaml['types'] }
    foreach ($type in @($types)) {
        if ($type -isnot [System.Collections.IDictionary] -or "$($type['id'])" -notmatch '^[a-z0-9-]+$') {
            $result.Problems.Add("app-types.yml has an entry with no id in lower-case-with-dashes: '$type'")
            continue
        }
        $id = "$($type['id'])"
        if ($id -eq 'core') { $result.Problems.Add("app-types.yml names a type 'core', which is reserved for rules that fit every app type") }
        elseif ($result.Ids.Contains($id)) { $result.Problems.Add("app-types.yml lists '$id' more than once") }
        else { $result.Ids.Add($id) }
        if ("$($type['name'])" -notmatch '\S') { $result.Problems.Add("app-types.yml type '$id' has no name") }
        if ("$($type['docs'])" -notmatch '^https://\S+$') { $result.Problems.Add("app-types.yml type '$id' needs docs, the URL of Microsoft's page for it") }
    }
    if ($result.Ids.Count -eq 0 -and $result.Problems.Count -eq 0) { $result.Problems.Add("app-types.yml lists no types") }
    $result
}

# ADR-0084: scope is 'core' (every app type) or a list of the app types in app-types.yml, never all of them: a type
# added later would be left out of a rule that lists every type today, so such a rule says core.
function Get-ScopeProblem {
    param([Parameter(Mandatory)] [System.Collections.IDictionary] $Rule, [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]] $Known)

    if ($Rule.Contains('projectTypes')) { "projectTypes is retired: write scope, core or the app types it applies to (ADR-0084)" }
    if ("$($Rule['status'])" -eq 'retired') { return }
    $scope = $null
    if ($Rule.Contains('scope')) { $scope = $Rule['scope'] }
    if ($scope -is [string]) {
        if ($scope -eq 'core') { return }
        if ($scope -match '\S') { return "scope '$scope' must be core, or a list of app types such as [web-api, blazor]" }
    }
    $types = @(@($scope) | Where-Object { "$_" -match '\S' } | ForEach-Object { "$_" })
    if (-not $types) { return "is missing 'scope': core, or the app types in app-types.yml it applies to" }
    if ('core' -in $types) { return "scope: core stands alone, written as core, not in a list" }
    foreach ($type in $types) {
        if ($type -notin $Known) { "app type '$type' isn't one of app-types.yml's: $($Known -join ', ')" }
    }
    if ($Known.Count -gt 0 -and @($Known | Where-Object { $_ -notin $types }).Count -eq 0) {
        "scope lists every app type: write core, so a type added later is covered too"
    }
}

# ADR-0090: the conditions a rule's when can name, from docs/standards/conditions.yml, the one list of them. Each has an
# id, a meaning, and either intake (the intake card whose answer settles it, with the options that make it hold and not
# hold) or recordedBy (where else it's recorded). Returns the ids, and the file's problems as messages.
function Read-Condition {
    param([Parameter(Mandatory)] [string] $StandardsPath)

    $path = Join-Path $StandardsPath 'conditions.yml'
    $result = [pscustomobject]@{ Ids = [System.Collections.Generic.List[string]]::new(); Problems = [System.Collections.Generic.List[string]]::new() }
    if (-not (Test-Path -LiteralPath $path)) {
        $result.Problems.Add("conditions.yml is missing from $StandardsPath; it lists the conditions a rule's when names (ADR-0090)")
        return $result
    }
    $yaml = ConvertFrom-Yaml -Yaml (Get-Content -LiteralPath $path -Raw)
    $conditions = $null
    if ($yaml -is [System.Collections.IDictionary] -and $yaml.Contains('conditions')) { $conditions = $yaml['conditions'] }
    foreach ($condition in @($conditions | Where-Object { $null -ne $_ })) {
        if ($condition -isnot [System.Collections.IDictionary] -or "$($condition['id'])" -cnotmatch '^[a-z0-9]+(-[a-z0-9]+)*$') {
            $id = if ($condition -is [System.Collections.IDictionary]) { $condition['id'] } else { $condition }
            $result.Problems.Add("conditions.yml has an entry whose id '$id' isn't in lower-case-with-dashes")
            continue
        }
        $id = "$($condition['id'])"
        if ($result.Ids.Contains($id)) { $result.Problems.Add("conditions.yml lists '$id' more than once") }
        else { $result.Ids.Add($id) }
        if ("$($condition['meaning'])" -notmatch '\S') { $result.Problems.Add("conditions.yml condition '$id' has no meaning") }
        $hasIntake = $condition.Contains('intake') -and $null -ne $condition['intake']
        $hasRecordedBy = $condition.Contains('recordedBy') -and "$($condition['recordedBy'])" -match '\S'
        if ($hasIntake -eq $hasRecordedBy) {
            $result.Problems.Add("conditions.yml condition '$id' needs either intake (the card that settles it) or recordedBy (where else it's recorded), not both or neither")
            continue
        }
        if ($hasIntake) {
            $intake = $condition['intake']
            if ($intake -isnot [System.Collections.IDictionary] -or "$($intake['card'])" -notmatch '\S') {
                $result.Problems.Add("conditions.yml condition '$id' has an intake with no card")
                continue
            }
            $yes = @(@($intake['yes']) | Where-Object { $_ } | ForEach-Object { "$_" })
            $no = @(@($intake['no']) | Where-Object { $_ } | ForEach-Object { "$_" })
            foreach ($option in @($yes | Where-Object { $_ -in $no })) {
                $result.Problems.Add("conditions.yml condition '$id' lists the option '$option' as both yes and no")
            }
        }
    }
    if ($result.Ids.Count -eq 0 -and $result.Problems.Count -eq 0) { $result.Problems.Add("conditions.yml lists no conditions") }
    $result
}

# ADR-0090 decision 8's two forms of a condition about the app, "for a server-side app where..." and "if the app...",
# and "apps that...".
$script:AppCondition = '(?i)\bfor (a|an) ([\w-]+ ){0,3}(app|application)s?\b|\b(if|when|unless|where) (the|your|an?) ([\w-]+ ){0,2}(app|application|site)s?\b|\b(apps?|applications?) that\b'

# ADR-0090: when is a list of the conditions in conditions.yml, all of which must hold for the rule to apply.
function Get-WhenProblem {
    param([Parameter(Mandatory)] [System.Collections.IDictionary] $Rule, [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]] $Known)

    $hasUnconditional = $Rule.Contains('unconditional') -and "$($Rule['unconditional'])" -match '\S'
    if ($hasUnconditional -and $Rule.Contains('when')) {
        "unconditional and when say opposite things: a rule has a when, or a reason it holds for every app, not both"
    }
    if (-not $Rule.Contains('when')) {
        # Decision 8: a rule carries its source's conditions. The pattern is narrow and still finds descriptions ("when
        # the app starts"), so a rule whose phrase isn't a condition on which apps it holds for says why in unconditional.
        if ("$($Rule['basis'])" -eq 'authority' -and "$($Rule['status'])" -ne 'retired' -and -not $hasUnconditional) {
            $texts = @(@($(if ($Rule.Contains('quotes')) { $Rule['quotes'] })) | Where-Object { $_ -is [System.Collections.IDictionary] } | ForEach-Object { "$($_['text'])" })
            $phrases = @($texts | ForEach-Object { [regex]::Matches($_, $script:AppCondition) | ForEach-Object Value } | Select-Object -Unique)
            if ($phrases) {
                "a quote names a condition about the app ('$($phrases -join "', '")'), and the rule has no when: add the conditions from conditions.yml, or unconditional with the reason the phrase isn't one (ADR-0090)"
            }
        }
        return
    }
    $when = $Rule['when']
    if ($when -is [string] -or $when -is [System.Collections.IDictionary]) {
        return "when must be a list of conditions, such as [has-sign-in]"
    }
    $ids = @(@($when) | Where-Object { "$_" -match '\S' } | ForEach-Object { "$_" })
    if (-not $ids) { return "when is empty: leave it out for a rule that holds for every app" }
    foreach ($id in $ids) {
        if ($id -cnotin $Known) { "condition '$id' isn't one of conditions.yml's: $($Known -join ', ')" }
    }
}

# ADR-0090 decision 13: diagnostics is the list of analyzer and compiler IDs whose findings are the rule's own, such as
# IDE0063 or CS8602. Build-AgentRules keeps an ID only should rules list as a warning, so a rule that lists one has a
# build gate that reports it.
$script:DiagnosticId = '^[A-Z]+[0-9]+$'

function Get-DiagnosticsProblem {
    param([Parameter(Mandatory)] [System.Collections.IDictionary] $Rule)

    if (-not $Rule.Contains('diagnostics')) { return }
    $diagnostics = $Rule['diagnostics']
    if ($diagnostics -is [string] -or $diagnostics -is [System.Collections.IDictionary]) {
        return 'diagnostics must be a list of IDs, such as [IDE0063, CS8602]'
    }
    $ids = @(@($diagnostics) | ForEach-Object { "$_" })
    if (-not $ids) { return 'diagnostics is empty: leave it out for a rule no analyzer reports' }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($id in $ids) {
        if ($id -cnotmatch $script:DiagnosticId) { "diagnostic '$id' isn't an analyzer or compiler ID, such as CA1051 or CS8602" }
        elseif (-not $seen.Add($id)) { "diagnostic '$id' is listed more than once" }
    }
    $builds = @(@($(if ($Rule.Contains('enforcement')) { $Rule['enforcement'] })) | Where-Object {
            $_ -is [System.Collections.IDictionary] -and "$($_['kind'])" -eq 'gate' -and "$($_['how'])" -match '^build:'
        })
    if (-not $builds) { "diagnostics are listed, but the rule has no build gate to report them: add a 'build:' gate part, or leave diagnostics out (ADR-0090)" }
}

# ADR-0090 decision 17: an agent's proposal isn't a rule. It has an id, a statement, a strength from its own wording and
# an origin saying who proposed it, when and where; it has no enforcement, so no check enforces it until the owner adopts
# it into a standard. Its id is never a rule's, so adopting it keeps the id.
function Get-ProposalFileProblem {
    param([Parameter(Mandatory)] [string] $ProposalsPath, [Parameter(Mandatory)] [hashtable] $Seen)

    if (-not $ProposalsPath -or -not (Test-Path -LiteralPath $ProposalsPath -PathType Container)) { return }
    foreach ($file in Get-ChildItem -Path $ProposalsPath -Filter '*.md' -File | Sort-Object Name) {
        $where = "proposals/$($file.Name)"
        $frontMatter = Read-FrontMatter -Path $file.FullName
        if ($null -eq $frontMatter -or -not $frontMatter.Contains('proposals') -or -not (Test-Present $frontMatter['proposals'])) {
            New-Problem -File $where -Message 'front matter has no proposals'
            continue
        }
        foreach ($proposal in @($frontMatter['proposals'])) {
            $id = if ($proposal -is [System.Collections.IDictionary] -and $proposal.Contains('id')) { "$($proposal['id'])" } else { $null }
            foreach ($field in 'id', 'statement', 'strength', 'origin') {
                if ($proposal -isnot [System.Collections.IDictionary] -or -not $proposal.Contains($field) -or -not (Test-Present $proposal[$field])) {
                    New-Problem -File $where -RuleId $id -Message "proposal is missing '$field'"
                }
            }
            if ($proposal -isnot [System.Collections.IDictionary]) { continue }
            if ($id) {
                if ($Seen.ContainsKey($id)) { New-Problem -File $where -RuleId $id -Message "id '$id' is already used in $($Seen[$id])" }
                else { $Seen[$id] = $where }
            }
            if ($proposal.Contains('strength') -and (Test-Present $proposal['strength']) -and "$($proposal['strength'])" -cnotin $script:Strengths) {
                New-Problem -File $where -RuleId $id -Message "strength '$($proposal['strength'])' must be one of: $($script:Strengths -join ', ') (ADR-0090)"
            }
            if ($proposal.Contains('enforcement')) {
                New-Problem -File $where -RuleId $id -Message 'a proposal has no enforcement: no check enforces it until the owner adopts it into a standard (ADR-0090 decision 17)'
            }
            # Not "$origin = if (...)": an if statement's output is enumerated, so a one-part list would become the part.
            $origin = $null
            if ($proposal.Contains('origin')) { $origin = $proposal['origin'] }
            if ($null -ne $origin -and ($origin -is [string] -or $origin -is [System.Collections.IDictionary] -or $origin -isnot [System.Collections.IEnumerable])) {
                New-Problem -File $where -RuleId $id -Message "a proposal's origin must be a list of parts, each with part, by: agent and proposed"
                continue
            }
            foreach ($part in @($origin | Where-Object { $null -ne $_ })) {
                if ($part -isnot [System.Collections.IDictionary]) {
                    New-Problem -File $where -RuleId $id -Message "a proposal's origin part '$part' must have part, by: agent and proposed"
                    continue
                }
                if ("$($part['part'])" -notmatch '\S') { New-Problem -File $where -RuleId $id -Message "a proposal's origin part has no 'part': what it proposes" }
                if ("$($part['by'])" -cne 'agent') {
                    New-Problem -File $where -RuleId $id -Message "a proposal's origin part is by '$($part['by'])', but a proposal is an agent's: a part in the owner's words is a kit default in a standard"
                }
                $proposed = "$($part['proposed'])"
                if ($proposed -notmatch '^(\S+), \S' -or -not (Test-IsoDate $Matches[1])) {
                    New-Problem -File $where -RuleId $id -Message "a proposal's origin part proposed '$proposed' must read 'YYYY-MM-DD, where'"
                }
            }
        }
    }
}

function New-Problem {
    param([string] $File, [string] $RuleId, [string] $Message)
    [pscustomobject]@{ File = $File; RuleId = $RuleId; Message = $Message }
}

function Get-RuleSourceProblem {
    param(
        [Parameter(Mandatory)] [string] $StandardsPath,
        [Parameter(Mandatory)] [string] $AdrPath,
        [string] $ProposalsPath
    )

    $appTypes = Read-AppType -StandardsPath $StandardsPath
    foreach ($message in $appTypes.Problems) { New-Problem -File 'app-types.yml' -Message $message }
    $conditions = Read-Condition -StandardsPath $StandardsPath
    foreach ($message in $conditions.Problems) { New-Problem -File 'conditions.yml' -Message $message }
    $seen = @{}
    foreach ($file in Get-ChildItem -Path $StandardsPath -Filter '*.md' -File | Sort-Object Name) {
        $frontMatter = Read-FrontMatter -Path $file.FullName
        if ($null -eq $frontMatter) {
            New-Problem -File $file.Name -Message 'has no YAML front matter'
            continue
        }
        if (-not $frontMatter.Contains('rules') -or -not (Test-Present $frontMatter['rules'])) {
            New-Problem -File $file.Name -Message 'front matter has no rules'
            continue
        }

        foreach ($rule in $frontMatter['rules']) {
            $ruleId = if ($rule.Contains('id')) { "$($rule['id'])" } else { $null }
            foreach ($field in $script:RequiredFields) {
                if (-not $rule.Contains($field) -or -not (Test-Present $rule[$field])) {
                    New-Problem -File $file.Name -RuleId $ruleId -Message "is missing '$field'"
                }
            }
            if ($ruleId) {
                if ($seen.ContainsKey($ruleId)) {
                    New-Problem -File $file.Name -RuleId $ruleId -Message "id '$ruleId' is already used in $($seen[$ruleId])"
                }
                else {
                    $seen[$ruleId] = $file.Name
                }
            }
            foreach ($field in $script:AllowedValues.Keys) {
                if ($rule.Contains($field) -and (Test-Present $rule[$field]) -and "$($rule[$field])" -notin $script:AllowedValues[$field]) {
                    $replaced = if ($field -eq 'status' -and "$($rule[$field])" -eq 'proposed') { ": strength replaced it, so a rule in force is accepted, at the strength its source's words give (ADR-0090)" }
                    elseif ($field -eq 'layer' -and "$($rule[$field])" -eq 'floor') { ": there is no floor layer; a developer's preferences rank above the kit's defaults, which rank above the authorities (ADR-0090 decision 16)" }
                    else { '' }
                    New-Problem -File $file.Name -RuleId $ruleId -Message "$field '$($rule[$field])' must be one of: $($script:AllowedValues[$field] -join ', ')$replaced"
                }
            }
            if ($rule.Contains('enforcement') -and (Test-Present $rule['enforcement'])) {
                foreach ($message in @(Get-EnforcementProblem -Enforcement $rule['enforcement'])) {
                    New-Problem -File $file.Name -RuleId $ruleId -Message $message
                }
            }
            # Only sources that are valid count toward the basis; a rule with none already has a problem above.
            $validSources = @(@($(if ($rule.Contains('sources')) { $rule['sources'] })) | Where-Object {
                    (Test-Present $_) -and -not (Get-SourceProblem -Source "$_" -AdrPath $AdrPath)
                })
            if ($rule.Contains('basis') -and $validSources -and "$($rule['basis'])" -in $script:AllowedValues['basis']) {
                foreach ($message in @(Get-BasisProblem -Basis "$($rule['basis'])" -Sources $validSources)) {
                    New-Problem -File $file.Name -RuleId $ruleId -Message $message
                }
            }
            $basis = "$($rule['basis'])"
            if ($script:LayersForBasis.ContainsKey($basis) -and "$($rule['layer'])" -in $script:AllowedValues['layer'] -and
                "$($rule['layer'])" -notin $script:LayersForBasis[$basis]) {
                New-Problem -File $file.Name -RuleId $ruleId -Message "basis '$basis' can't have layer '$($rule['layer'])': use $($script:LayersForBasis[$basis] -join ' or ') (ADR-0082)"
            }
            # ADR-0103: the types stay apart, so agent rules have their own file and nothing else goes in it.
            $inAgentFile = $file.Name -eq $script:AgentRulesFile
            if ($basis -eq 'agent' -and -not $inAgentFile) {
                New-Problem -File $file.Name -RuleId $ruleId -Message "basis 'agent' goes only in $($script:AgentRulesFile), the agent rules' own file (ADR-0103)"
            }
            elseif ($inAgentFile -and $basis -ne 'agent') {
                New-Problem -File $file.Name -RuleId $ruleId -Message "$($script:AgentRulesFile) holds only agent rules, not basis '$basis': move it to its topic's file (ADR-0103)"
            }
            if ($basis -eq 'agent' -and -not ($rule.Contains('origin') -and (Test-Present $rule['origin']))) {
                New-Problem -File $file.Name -RuleId $ruleId -Message "an agent rule needs an origin quoting its approver's adopting words; ratified can't stand in for them (ADR-0103)"
            }
            foreach ($message in @(Get-ScopeProblem -Rule $rule -Known $appTypes.Ids)) {
                New-Problem -File $file.Name -RuleId $ruleId -Message $message
            }
            foreach ($message in @(Get-WhenProblem -Rule $rule -Known $conditions.Ids)) {
                New-Problem -File $file.Name -RuleId $ruleId -Message $message
            }
            foreach ($message in @(Get-DiagnosticsProblem -Rule $rule)) {
                New-Problem -File $file.Name -RuleId $ruleId -Message $message
            }
            foreach ($message in @(Get-StrengthProblem -Rule $rule)) {
                New-Problem -File $file.Name -RuleId $ruleId -Message $message
            }
            foreach ($message in @(Get-OriginProblem -Rule $rule)) {
                New-Problem -File $file.Name -RuleId $ruleId -Message $message
            }
            foreach ($message in @(Get-RatifiedProblem -Rule $rule -AdrPath $AdrPath)) {
                New-Problem -File $file.Name -RuleId $ruleId -Message $message
            }
            foreach ($message in @(Get-QuoteProblem -Rule $rule)) {
                New-Problem -File $file.Name -RuleId $ruleId -Message $message
            }
            if ($rule.Contains('sources')) {
                foreach ($source in @($rule['sources'])) {
                    $message = Get-SourceProblem -Source "$source" -AdrPath $AdrPath
                    if ($message) {
                        New-Problem -File $file.Name -RuleId $ruleId -Message $message
                    }
                }
            }
        }
    }
    if ($ProposalsPath) { Get-ProposalFileProblem -ProposalsPath $ProposalsPath -Seen $seen }
}

# Prints every problem and returns 0 when every rule is traceable, otherwise 1.
function Invoke-RuleSourceCheck {
    param(
        [Parameter(Mandatory)] [string] $StandardsPath,
        [Parameter(Mandatory)] [string] $AdrPath,
        [string] $ProposalsPath
    )

    $problems = @(Get-RuleSourceProblem -StandardsPath $StandardsPath -AdrPath $AdrPath -ProposalsPath $ProposalsPath)
    foreach ($problem in $problems) {
        $where = if ($problem.RuleId) { "$($problem.File) $($problem.RuleId)" } else { $problem.File }
        Write-Host "  $where`: $($problem.Message)" -ForegroundColor Red
    }

    if ($problems) {
        Write-Host "`n$($problems.Count) rule problem(s) in $StandardsPath." -ForegroundColor Red
        return 1
    }

    $ruleCount = 0
    foreach ($file in Get-ChildItem -Path $StandardsPath -Filter '*.md' -File) {
        $ruleCount += @((Read-FrontMatter -Path $file.FullName)['rules']).Count
    }
    $noun = if ($ruleCount -eq 1) { 'rule' } else { 'rules' }
    Write-Host "$ruleCount $noun, all traceable to a source and an enforcement." -ForegroundColor Green
    0
}

# Run when invoked as a script; stay quiet when dot-sourced (the tests do that).
if ($MyInvocation.InvocationName -ne '.') {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    if (-not $StandardsPath) { $StandardsPath = Join-Path $repoRoot 'docs' 'standards' }
    if (-not $AdrPath) { $AdrPath = Join-Path $repoRoot 'docs' 'adr' }
    # ADR-0090 decision 17: agents' proposals, beside the standards; an app has none, so a missing folder is skipped.
    if (-not $ProposalsPath) { $ProposalsPath = Join-Path $repoRoot 'docs' 'proposals' }
    exit (Invoke-RuleSourceCheck -StandardsPath $StandardsPath -AdrPath $AdrPath -ProposalsPath $ProposalsPath)
}
