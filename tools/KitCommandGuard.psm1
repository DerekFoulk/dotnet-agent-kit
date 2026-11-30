#Requires -Version 7.6
# The command guard (ADR-0077): a Claude Code PreToolUse hook that resolves each Bash or PowerShell command the way the
# shell will, then applies the ask rules of .claude/settings.json to what it resolved.

Set-StrictMode -Version Latest

# Whether a permission rule such as "Bash(git push *)" covers a command, as Claude Code's permissions page describes
# the syntax: '*' matches any text (newlines too), a trailing ' *' that is the rule's only wildcard also matches the
# bare command, and a trailing ':*' is the older prefix form, whose text before it is literal. '[', ']', '?' and '`'
# are literal. Only rules for the given tool count. Matching is case-sensitive unless -IgnoreCase; Claude Code
# matches PowerShell rules case-insensitively.
function Test-PermissionRuleMatch {
    param(
        [Parameter(Mandatory)] [string] $Rule,
        [Parameter(Mandatory)] [string] $Tool,
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Command,
        [switch] $IgnoreCase
    )

    $open = "$Tool("
    if (-not $Rule.StartsWith($open, [StringComparison]::Ordinal) -or -not $Rule.EndsWith(')', [StringComparison]::Ordinal)) { return $false }
    $pattern = $Rule.Substring($open.Length, $Rule.Length - $open.Length - 1)
    $comparison = if ($IgnoreCase) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }

    if ($pattern.EndsWith(':*', [StringComparison]::Ordinal) -and $pattern.Length -gt 2) {
        $prefix = $pattern.Substring(0, $pattern.Length - 2)
        return [string]::Equals($Command, $prefix, $comparison) -or $Command.StartsWith("$prefix ", $comparison)
    }
    if ($pattern -match '^([^*]+) \*$' -and [string]::Equals($Command, $Matches[1], $comparison)) { return $true }
    Test-WildcardMatch -Pattern $pattern -Text $Command -IgnoreCase:$IgnoreCase
}

# Whether text matches a rule's wildcard pattern, where '*' matches any text (newlines too) and every other character
# is itself.
function Test-WildcardMatch {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Pattern, [Parameter(Mandatory)] [AllowEmptyString()] [string] $Text, [switch] $IgnoreCase)

    $regex = '\A' + (($Pattern.Split('*') | ForEach-Object { [regex]::Escape($_) }) -join '.*') + '\z'
    $options = [Text.RegularExpressions.RegexOptions]::Singleline -bor [Text.RegularExpressions.RegexOptions]::CultureInvariant
    if ($IgnoreCase) { $options = $options -bor [Text.RegularExpressions.RegexOptions]::IgnoreCase }
    [regex]::IsMatch($Text, $regex, $options)
}

# The commands the ask rules name for a tool, by program and, where the rule names one, subcommand: "*git *push*"
# names git and push, "Bash(git clean *)" git and clean, "PowerShell(./tools/New-KitApp*)" that script alone. The
# program is the rule's first word (after "&" or "."), as a wildcard, cut after its first literal part when more
# follows ("*Initialize-DevMachine*-I*", one word, names *Initialize-DevMachine*); the subcommand is the plain text that
# starts its second word, unless that's an option. A value built when a command runs could make it an asked form only
# if the command is one of these.
function Get-AskedCommand {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [string[]] $AskRules, [Parameter(Mandatory)] [string] $Tool)

    foreach ($rule in $AskRules) {
        if (-not $rule.StartsWith("$Tool(", [StringComparison]::Ordinal) -or -not $rule.EndsWith(')', [StringComparison]::Ordinal)) { continue }
        $pattern = $rule.Substring($Tool.Length + 1, $rule.Length - $Tool.Length - 2)
        if ($pattern.EndsWith(':*', [StringComparison]::Ordinal)) { $pattern = $pattern.Substring(0, $pattern.Length - 2) }
        $parts = @($pattern.Split(' ') | Where-Object { $_ })
        if ($parts.Count -and $parts[0] -cin '&', '.') { $parts = @($parts | Select-Object -Skip 1) }
        if (-not $parts.Count) { continue }
        # Up to the first literal part with a name in it: ./*playwright.ps1 is one program, not "./*".
        $program = [regex]::Match($parts[0], '\A(?:[^*A-Za-z0-9]*\*)*[^*]*[A-Za-z0-9][^*]*\*')
        $subcommand = if ($parts.Count -gt 1) { $parts[1].TrimStart('*').Split('*')[0] }
        $subcommand = if ($subcommand -and -not $subcommand.StartsWith('-')) { $subcommand }
        # The rule's fixed text past its program and a subcommand that is a name: an option ("-X", "--force") or a
        # refspec (":", "+"), maybe quoted, starts its word, and a path (./tools/Install-PlaywrightBrowser, or the
        # "/.." of "pwsh */..*", whose "subcommand" no word equals) is the script a command runs, in the subcommand's
        # place, where Test-AskedCommand asks for any built word; a name ("create", "install") a built value inside a
        # word could make, so InWord.
        $tail = @(($parts | Select-Object -Skip 1) -join ' ' -split '[*\s]' | Where-Object { $_ })
        if ($subcommand -cmatch '\A[A-Za-z][A-Za-z0-9-]*\z' -and $tail.Count -and $tail[0] -ceq $subcommand) { $tail = @($tail | Select-Object -Skip 1) }
        [pscustomobject]@{
            Program    = if ($program.Success) { $program.Value } else { $parts[0] }
            Subcommand = $subcommand
            InWord     = [bool] @($tail | Where-Object { $_[0] -notin '-', '+', ':', "'", '"' -and $_ -notmatch '[\\/]' }).Count
        }
    }
}

# Whether a resolved command could be one the ask rules name (Get-AskedCommand): its program, by any of its spellings
# (Get-PlainPathWord, with a short name or a glob resolved in WorkingDirectory), matches an asked program, and the rule
# names no subcommand, or one of the command's words is that subcommand (a path by its last part: .../playwright.ps1),
# or the subcommand's place holds a word built when the command runs. That place is the first word after the program
# that isn't an option, read both ways: with every option taking no value (git --no-pager $p) and with each taking the
# next word (git -C . $p). A program that is itself built could be anything. A built word elsewhere counts unless it's
# inert (Set-BashInertWord, or PowerShell's one-string arguments): one word that starts with fixed text other than
# "-", so it can't be an option or a refspec, which is all an asked rule's text past its subcommand names, unless that
# text is one a value inside a word could make (InWord: "pwsh */..*", "*gh release* create *").
function Test-AskedCommand {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [AllowEmptyCollection()] [object[]] $Asked, [string] $WorkingDirectory
    )

    $words = $Resolved.Words
    $start = Get-InnerStart -Words $words -Tool $Tool
    if ($start -ge $words.Count) { return $false }
    if ($Resolved.Built[$start]) { return $true }
    $inert = @(if ($Resolved.PSObject.Properties['Inert']) { $Resolved.Inert })
    $built = @(for ($i = 0; $i -lt $words.Count; $i++) { if ($i -ne $start -and $Resolved.Built[$i]) { $i } })
    $open = @($built | Where-Object { -not ($_ -lt $inert.Count -and $inert[$_]) })
    $names = @($words[$start]) + @(Get-PlainPathWord -Words @($words[$start]) -WorkingDirectory $WorkingDirectory)
    $rest = @($words | Select-Object -Skip ($start + 1))
    $places = @(Get-SubcommandPlace -Words $words -Start ($start + 1))
    # The script pwsh runs is its -File's value, wherever that comes (pwsh -WorkingDirectory . -File x.ps1), spelled
    # with one dash or two (--file).
    if ($words[$start].Replace('\', '/') -match '(?:\A|/)(?i:pwsh|powershell)(?:\.exe)?\z') {
        $places += @(for ($i = $start + 1; $i + 1 -lt $words.Count; $i++) { if ($words[$i] -match '\A--?(?i:f|fi|fil|file)\z') { $i + 1 } })
    }
    $builtSubcommand = [bool] @($places | Where-Object { $Resolved.Built[$_] }).Count
    foreach ($command in $Asked) {
        if (-not @($names | Where-Object { Test-WildcardMatch -Pattern $command.Program -Text $_ -IgnoreCase }).Count) { continue }
        if ($builtSubcommand) { return $true }
        if ($command.Subcommand) {
            $leaves = $rest | ForEach-Object { $_.Substring($_.Replace('\', '/').LastIndexOf('/') + 1) }
            if (-not @($leaves | Where-Object { [string]::Equals($_, $command.Subcommand, [StringComparison]::OrdinalIgnoreCase) }).Count) { continue }
        }
        if ($open.Count -or ($built.Count -and $command.InWord)) { return $true }
    }
    $false
}

# The global options of git and gh that always take the next word as their value (git's and gh's own docs: git -C
# <path>, -c <name>=<value>; gh -R <repo>), so the word after one is never the subcommand.
$script:ValuedGlobalOption = @{
    git = @('-C', '-c', '--git-dir', '--work-tree', '--namespace', '--super-prefix', '--config-env', '--attr-source')
    gh  = @('-R', '--repo')
}

# Where a command's subcommand may be, from Start: the first word that isn't an option, with every option taking no
# value, and again with each option that has no "=" taking the next word as its value. An option of git's or gh's that
# always takes one (ValuedGlobalOption) takes it in both readings.
function Get-SubcommandPlace {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [int] $Start)

    $program = ''
    if ($Start -ge 1 -and $Start - 1 -lt $Words.Count) {
        $leaf = $Words[$Start - 1].Replace('\', '/')
        $program = ($leaf.Substring($leaf.LastIndexOf('/') + 1) -replace '(?i)\.exe\z', '').ToLowerInvariant()
    }
    $always = if ($script:ValuedGlobalOption.ContainsKey($program)) { $script:ValuedGlobalOption[$program] } else { @() }
    foreach ($valued in $false, $true) {
        $i = $Start
        while ($i -lt $Words.Count -and $Words[$i].StartsWith('-')) {
            $hasNext = $i + 1 -lt $Words.Count
            $takes = $hasNext -and ($Words[$i] -cin $always -or ($valued -and -not $Words[$i].Contains('=') -and -not $Words[$i + 1].StartsWith('-')))
            $i += if ($takes) { 2 } else { 1 }
        }
        if ($i -lt $Words.Count) { $i }
    }
}

# One argument of a PowerShell command as the command receives it: a string with its quotes and backtick escapes
# resolved, a parameter by its name (and ":value"), anything computed at run time (a variable, an expression) as
# written.
function ConvertTo-PowerShellWord {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    if ($Element -is [Management.Automation.Language.StringConstantExpressionAst] -or
        $Element -is [Management.Automation.Language.ExpandableStringExpressionAst]) {
        return $Element.Value
    }
    if ($Element -is [Management.Automation.Language.CommandParameterAst]) {
        # The parser keeps a backtick inside a parameter's name ("-Mo`de"); PowerShell binds it without one.
        $word = '-' + ($Element.ParameterName -replace '`(.)', '$1')
        if ($Element.Argument) { $word += ':' + (ConvertTo-PowerShellWord -Element $Element.Argument) }
        return $word
    }
    # A list of plain strings by its values, joined by commas, as PowerShell's Legacy mode passes it to a native
    # program; the list as written, which the Windows and Standard modes pass, is its plain form
    # (ConvertTo-PowerShellPlainWord).
    if (Test-PowerShellConstantList -Element $Element) { return ($Element.Elements | ForEach-Object { [string] $_.Value }) -join ',' }
    $Element.Extent.Text
}

# Whether a PowerShell argument is a list of plain strings or numbers (name,publishedAt; 'a','b'), none with white
# space or a quote in its value. A native program gets it as one word of fixed text: checked with pwsh 7.7
# (2026-11-29), git rev-parse --sq-quote showed "name,publishedAt" as one word in the Windows, Standard and Legacy
# modes, and 'x','--force' as the text as written in the first two and x,--force in Legacy. Without white space or a
# quote, the program's own argument parser can't split it.
function Test-PowerShellConstantList {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    $Element -is [Management.Automation.Language.ArrayLiteralAst] -and
    -not @($Element.Elements | Where-Object {
            -not ($_ -is [Management.Automation.Language.StringConstantExpressionAst] -or $_ -is [Management.Automation.Language.ConstantExpressionAst]) -or
            ([string] $_.Value) -match '[\s''"`]'
        }).Count
}

# Each command in a PowerShell command line, from PowerShell's own parser: Words holds the command as it will run
# ("&" or "." first when it's invoked with one), with a variable the input set to a constant read as its value
# (Get-PowerShellFixedVariable), and Built, beside each word, the variable that makes it a value known only when the
# command runs (or $null), and Inert whether such a word can't be an option (Test-PowerShellOneString). Runs names
# code that runs inside an argument: ( ), @( ), $( ) or { }, or a
# variable the input fills from a command's output. Throws when the text doesn't parse, since PowerShell won't run it
# either and nothing it holds can be resolved.
function Get-PowerShellCommand {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Command)

    $tokens = $null
    $errors = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput($Command, [ref] $tokens, [ref] $errors)
    if ($errors.Count) { throw "PowerShell can't parse it: $($errors[0].Message)" }

    $fixed = Get-PowerShellFixedVariable -Ast $ast
    $filled = Get-PowerShellFilledVariable -Ast $ast -Fixed $fixed
    $listed = Get-PowerShellListedVariable -Ast $ast
    $legacy = $Command -match '(?i)PSNativeCommandArgumentPassing'
    $isCommand ={ param($node) $node -is [Management.Automation.Language.CommandAst] }
    # A variable that names a provider path, such as ${C:\repo\.env}, reads that item as the input runs, as Get-Content
    # would, and a method call can read a file or run a program as a command can, wherever either sits: in an
    # argument, in a pipeline's input, in an assignment a later argument uses, or alone, as the output. Every command
    # the input holds asks for it, and so does an input with no command. So does a switch -File, which reads its file
    # itself, and ForEach-Object given a method's name that opens or reads (% ReadToEnd), or one in a variable. A
    # method that neither reads a file nor runs a program (Test-PowerShellSafeCall) doesn't ask, and an [IO.File] or
    # [IO.Directory] method's arguments are checked as the files it reads, as Get-Content's would be.
    # In an input that isn't plain (Test-PowerShellPlain), every method call asks, as on origin/main.
    $plain = Test-PowerShellPlain -Node $ast
    $readsItem = $ast.Find({ param($node) (Test-PowerShellProviderRead -Node $node) -or ($node -is [Management.Automation.Language.InvokeMemberExpressionAst] -and -not (Test-PowerShellSafeCall -Node $node) -and -not ($plain -and (Test-PowerShellFileCall -Node $node))) -or (Test-PowerShellIndirectCall -Node $node) }, $true)
    $commandAsts = @($ast.FindAll($isCommand, $true))
    if ($readsItem -and -not $commandAsts.Count) {
        return [pscustomobject]@{ Words = @($readsItem.Extent.Text); PlainWords = @($readsItem.Extent.Text); Built = @(, $null); Inert = @($false); Native = $false; Runs = $readsItem.Extent.Text }
    }
    # An [IO.File] or [IO.Directory] call's paths, as the files it reads: checked as Get-Content's arguments would be.
    # A path that isn't fixed text asks: written out with no variable or code in it, or built only from variables the
    # input set to constants (review round 2: a variable code built, an environment variable or a pipeline's $_ can
    # hold a denied file's path).
    foreach ($call in $ast.FindAll({ param($node) Test-PowerShellFileCall -Node $node }, $true)) {
        $count = if ($call.Member.Value -in 'Copy', 'Move', 'Replace', 'CreateSymbolicLink') { 3 } else { 1 }
        $arguments = @($call.Arguments | Select-Object -First $count)
        $unknown = @($arguments | Where-Object {
                if ($null -ne (Resolve-PowerShellFixedWord -Element $_ -Fixed $fixed)) { return $false }
                -not (Test-PowerShellLiteral -Element $_) -or [bool] $_.Find({ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] -or $node.GetType() -in $script:ComputedArgumentAst }, $true)
            })
        $words = @('Get-Content') + @($arguments | ForEach-Object { $value = Resolve-PowerShellFixedWord -Element $_ -Fixed $fixed; if ($null -ne $value) { $value } else { ConvertTo-PowerShellWord -Element $_ } })
        $built = @(, $null) + @($arguments | ForEach-Object {
                if ($null -ne (Resolve-PowerShellFixedWord -Element $_ -Fixed $fixed)) { $null }
                elseif ($_.Find({ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] }, $true) -or -not (Test-PowerShellLiteral -Element $_)) { $_.Extent.Text }
                else { $null }
            })
        [pscustomobject]@{ Words = [string[]] $words; PlainWords = [string[]] $words; Built = $built; Inert = [bool[]]::new($words.Count); Native = $false; Runs = if ($unknown.Count) { $unknown[0].Extent.Text } }
    }

    # What each piped command's pipe gives it (Get-PowerShellPipedItem), first, since a pipe whose lister the guard
    # can't read changes how every command in it is judged.
    $pipedItem = [Collections.Generic.Dictionary[object, object]]::new()
    $asOnMainPipes = [Collections.Generic.HashSet[object]]::new()
    foreach ($commandAst in $commandAsts) {
        $pipedItem[$commandAst] = Get-PowerShellPipedItem -CommandAst $commandAst -Listed $listed -Fixed $fixed
        if ($pipedItem[$commandAst] -and $pipedItem[$commandAst] -isnot [Management.Automation.Language.Ast] -and $pipedItem[$commandAst].PSObject.Properties['AsOnMain']) { [void] $asOnMainPipes.Add($commandAst.Parent) }
    }
    foreach ($commandAst in $commandAsts) {
        $words = [Collections.Generic.List[string]]::new()
        $built = [Collections.Generic.List[string]]::new()
        switch ($commandAst.InvocationOperator) {
            'Ampersand' { $words.Add('&'); $built.Add($null) }
            'Dot' { $words.Add('.'); $built.Add($null) }
        }
        $plainWords = [Collections.Generic.List[string]]::new($words)
        # Beside each word, whether it's a built one-string word that can't be an option (Test-PowerShellOneString).
        $inert = [Collections.Generic.List[bool]]::new()
        $nameAt = $words.Count
        $stopped = $false
        foreach ($element in $commandAst.CommandElements) {
            if ($stopped) {
                Add-PowerShellStopParsedWord -Text $element.Value -Words $words -PlainWords $plainWords -Built $built
                break
            }
            # The stop-parsing token itself doesn't reach the program; the parser holds the rest of the line in the
            # next element.
            $stopped = $element -is [Management.Automation.Language.StringConstantExpressionAst] -and
                $element.StringConstantType -eq 'BareWord' -and $element.Value -ceq '--%'
            if ($stopped) { continue }
            while ($inert.Count -lt $words.Count) { $inert.Add($false) }
            $value = Resolve-PowerShellFixedWord -Element $element -Fixed $fixed
            if ($null -ne $value) {
                # A variable a top-level statement set to a constant (Get-PowerShellFixedVariable), read as its value.
                $words.Add($value); $plainWords.Add($value); $built.Add($null); $inert.Add($false)
                continue
            }
            $words.Add((ConvertTo-PowerShellWord -Element $element))
            $plain = ConvertTo-PowerShellPlainWord -Element $element
            if ($null -ne $plain) { $plainWords.Add($plain) }
            # Any variable: the tool keeps none between calls, so its value comes from this input or the environment,
            # and either way is known only when the command runs. So is any other value that isn't written out as
            # text, such as a method call, an index or a list on a literal ('--forXe'.Replace('X','c')).
            $variable = $element.Find({ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] }, $true)
            # Assigned first: $( ) of an if that writes nothing would add an empty entry, not $null.
            $builtBy = if ($variable) { $variable.Extent.Text } elseif (-not (Test-PowerShellLiteral -Element $element)) { $element.Extent.Text } else { $null }
            $built.Add($builtBy)
            # Not in an input that sets how PowerShell passes arguments: Legacy mode splits a string at its quotes.
            $inert.Add([bool] $builtBy -and -not $legacy -and $plain -and (Test-PowerShellOneString -Element $element))
        }
        while ($inert.Count -lt $words.Count) { $inert.Add($false) }
        $name = $words[$nameAt]
        # Code inside an argument asks: any command can sit in it, which a wide allow such as "git commit *" would let
        # run unchecked, and the value it builds can name a denied file no rule sees (Get-Content (Join-Path $HOME
        # '.ssh/config')). So does a variable a command or a method filled. The one exception is a command whose
        # arguments are never files it reads (Test-PowerShellNoFileCommand: Join-Path, ForEach-Object, Write-Output),
        # given code that only computes: no command but such ones, no redirection, no [IO.File] write. The current
        # folder, (Get-Location) or (Get-Location).Path, is read as "." and isn't code.
        # In a pipe whose lister the guard can't read (Get-PowerShellPipedItem's AsOnMain), as origin/main judged it:
        # no exception for code, and any method call in it asks.
        $asOnMain = $commandAst.Parent -is [Management.Automation.Language.PipelineAst] -and $asOnMainPipes.Contains($commandAst.Parent)
        $noFile = -not $asOnMain -and (Test-PowerShellNoFileCommand -CommandAst $commandAst)
        $runs = $commandAst.Find({ param($node) $node.GetType() -in $script:ComputedArgumentAst -and -not (-not $asOnMain -and (Test-PowerShellLocation -Node $node)) -and -not ($noFile -and (Test-PowerShellComputeOnly -Node $node)) }, $true)
        if (-not $runs -and $asOnMain) { $runs = $commandAst.Parent.Find({ param($node) $node -is [Management.Automation.Language.InvokeMemberExpressionAst] }, $true) }
        # A provider read or a method the guard can't read comes first, so the reason names it, not a variable it fills.
        if (-not $runs) { $runs = $readsItem }
        if (-not $runs -and -not $noFile) {
            $runs = $commandAst.Find({ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] -and $filled.Contains((Get-PowerShellVariableName -Variable $node)) }, $true)
        }
        if (-not $runs) {
            $piped = $pipedItem[$commandAst]
            if ($piped -is [Management.Automation.Language.Ast]) { $runs = $piped }
            elseif ($piped -and $piped.PSObject.Properties['TreeRead']) {
                # The tree a written-out lister gives the reader, as a search of it the Read deny rules check; a
                # recursive filter (<folder>/**/<filter>) goes apart, as Below, since a glob in a folder isn't a path.
                $tree = [string[]] @($piped.TreeRead | Where-Object { $_ -notmatch '/\*\*/' })
                $below = [string[]] @($piped.TreeRead | Where-Object { $_ -match '/\*\*/' })
                [pscustomobject]@{ Words = $tree; PlainWords = $tree; Built = [object[]]::new($tree.Count); Inert = [bool[]]::new($tree.Count); Native = $false; Runs = $null; Below = $below }
            }
        }
        [pscustomobject]@{
            Words      = $words.ToArray()
            PlainWords = $plainWords.ToArray()
            Built      = $built.ToArray()
            Inert      = $inert.ToArray()
            Native     = -not (Test-PowerShellCommandName -Name $name)
            Runs       = if ($runs) { $runs.Extent.Text } else { $null }
        }
    }
}

# The variables a PowerShell input sets to a constant, by name (ignoring case), with their values: each top-level
# statement "$name = 'text'" (or a number), which runs before every statement after it. A name counts only when the
# input assigns it nowhere else (a foreach, another assignment, any scope's), uses it nowhere before that statement,
# and nothing in the input can set a variable by another route: dot-sourcing, Invoke-Expression, the *-Variable and
# Tee-Object cmdlets, a -OutVariable-style common parameter, the variable: drive or [ref]. An automatic variable is
# never read as fixed. A module the input imports that sets one isn't seen (ADR-0077's Known limits).
function Get-PowerShellFixedVariable {
    param([Parameter(Mandatory)] [Management.Automation.Language.ScriptBlockAst] $Ast)

    $fixed = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
    if (-not $Ast.EndBlock -or -not (Test-PowerShellPlain -Node $Ast) -or $Ast.Extent.Text -match '(?i)variable:|\[ref\]|PSDefaultParameterValues|ExecutionContext|PSCmdlet') { return $fixed }
    $setter = '^(?i:Invoke-Expression|iex|Set-Variable|sv|New-Variable|nv|Clear-Variable|clv|Remove-Variable|rv|Get-Variable|gv|Tee-Object|tee)$'
    # Every provider writer and location changer (ProviderWriter), which can reach the variable: drive through a path
    # built as it runs or one the pipe gives it (review round 6: cp, ren, cd "${a}:").
    $common = '^(?i:OutV|ov$|PipelineV|pv$|ErrorV|ev$|WarningV|wv$|InformationV|iv$)'
    foreach ($commandAst in $Ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true)) {
        # A command whose name is built as it runs (& $c) could be any of these.
        $name = $commandAst.GetCommandName()
        if ($commandAst.InvocationOperator -eq 'Dot' -or -not $name) { return $fixed }
        $name = $name -replace '\A.*\\', ''
        if ($name -match $setter) { return $fixed }
        $piped = $commandAst.Parent -is [Management.Automation.Language.PipelineAst] -and $commandAst.Parent.PipelineElements.IndexOf($commandAst) -gt 0
        if ($name -match $script:ProviderWriter -and ($piped -or @($commandAst.CommandElements | Select-Object -Skip 1 | Where-Object { -not (Test-PowerShellLiteral -Element $_) -or $_.Find({ param($n) $n -is [Management.Automation.Language.VariableExpressionAst] }, $true) }).Count)) { return $fixed }
        if (@($commandAst.CommandElements | Where-Object { $_ -is [Management.Automation.Language.CommandParameterAst] -and $_.ParameterName -match $common }).Count) { return $fixed }
    }
    $automatic = $script:AutomaticVariable
    $variables = @($Ast.FindAll({ param($n) $n -is [Management.Automation.Language.VariableExpressionAst] }, $true))
    $assignments = @($Ast.FindAll({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] }, $true))
    $loops = @($Ast.FindAll({ param($n) $n -is [Management.Automation.Language.ForEachStatementAst] -or $n -is [Management.Automation.Language.ParameterAst] }, $true))
    foreach ($statement in $Ast.EndBlock.Statements) {
        if ($statement -isnot [Management.Automation.Language.AssignmentStatementAst] -or $statement.Operator -ne 'Equals') { continue }
        $target = $statement.Left
        $constant = if ($statement.Right -is [Management.Automation.Language.CommandExpressionAst]) { $statement.Right.Expression }
        if ($target -isnot [Management.Automation.Language.VariableExpressionAst] -or $target.VariablePath.IsDriveQualified -or
            $constant -isnot [Management.Automation.Language.ConstantExpressionAst]) { continue }
        $name = Get-PowerShellVariableName -Variable $target
        if ($name -in $automatic -or $fixed.ContainsKey($name)) { continue }
        $named = { param($node) $node -is [Management.Automation.Language.VariableExpressionAst] -and (Get-PowerShellVariableName -Variable $node) -eq $name }
        $setTwice = @($assignments | Where-Object { $_ -ne $statement -and $_.Left.Find($named, $true) }).Count -or
            @($loops | Where-Object { ($_.PSObject.Properties['Variable'] -and (& $named $_.Variable)) -or ($_.PSObject.Properties['Name'] -and (& $named $_.Name)) }).Count
        $usedBefore = @($variables | Where-Object { (& $named $_) -and $_.Extent.StartOffset -lt $statement.Extent.StartOffset }).Count
        if (-not $setTwice -and -not $usedBefore) { $fixed[$name] = [string] $constant.Value }
    }
    # A name assigned twice by top-level statements is set twice: drop each one another assignment names.
    foreach ($name in @($fixed.Keys)) {
        $named = { param($node) $node -is [Management.Automation.Language.VariableExpressionAst] -and (Get-PowerShellVariableName -Variable $node) -eq $name }
        if (@($assignments | Where-Object { $_.Left.Find($named, $true) }).Count -ne 1) { [void] $fixed.Remove($name) }
    }
    $fixed
}

# The value one PowerShell argument has when every variable in it is one the input set to a constant (Fixed): the
# variable alone, or a string whose nested expressions are all such variables, with each replaced by its value; "."
# for the current folder (Test-PowerShellLocation); or $null when it isn't one of these.
function Resolve-PowerShellFixedWord {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element, [Parameter(Mandatory)] [AllowEmptyCollection()] [Collections.Generic.Dictionary[string, string]] $Fixed)

    if (Test-PowerShellLocation -Node $Element) { return '.' }
    if (-not $Fixed.Count) { return $null }
    $isFixed ={ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] -and -not $node.Splatted -and -not $node.VariablePath.IsDriveQualified -and $Fixed.ContainsKey((Get-PowerShellVariableName -Variable $node)) }
    if (& $isFixed $Element) { return $Fixed[(Get-PowerShellVariableName -Variable $Element)] }
    if ($Element -isnot [Management.Automation.Language.ExpandableStringExpressionAst] -or $Element.StringConstantType -notin 'BareWord', 'DoubleQuoted') { return $null }
    $nested = @($Element.NestedExpressions)
    if (-not $nested.Count -or @($nested | Where-Object { -not (& $isFixed $_) }).Count) { return $null }
    # Each nested expression's text by its place in the source, so a literal "`$x" elsewhere in the string stays.
    $start = $Element.Extent.StartOffset + [int] ($Element.StringConstantType -eq 'DoubleQuoted')
    $source = $Element.Extent.Text.Substring($start - $Element.Extent.StartOffset, $Element.Extent.Text.Length - [int] ($Element.StringConstantType -eq 'DoubleQuoted') * 2)
    # Only when the string has no backtick escape, so its text as written is its value but for the variables.
    if ($source.Contains('`')) { return $null }
    $text = [Text.StringBuilder]::new()
    $at = 0
    foreach ($node in $nested | Sort-Object { $_.Extent.StartOffset }) {
        $offset = $node.Extent.StartOffset - $start
        [void] $text.Append($source.Substring($at, $offset - $at)).Append($Fixed[(Get-PowerShellVariableName -Variable $node)])
        $at = $offset + $node.Extent.Text.Length
    }
    [void] $text.Append($source.Substring($at))
    $text.ToString()
}

# Whether a PowerShell argument is one string a native program gets as one word, whatever its variables hold, and
# starts with fixed text other than "-", so it can't be an option or a refspec: a double-quoted or bare string with
# a variable after its first character ("repos/$r/x", repos/$r/x). A variable alone isn't one: a list in it gives a
# word per element.
function Test-PowerShellOneString {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    if ($Element -isnot [Management.Automation.Language.ExpandableStringExpressionAst] -or $Element.StringConstantType -notin 'BareWord', 'DoubleQuoted') { return $false }
    $start = $Element.Extent.StartOffset + [int] ($Element.StringConstantType -eq 'DoubleQuoted')
    if (@($Element.NestedExpressions | Where-Object { $_.Extent.StartOffset -eq $start }).Count) { return $false }
    $Element.Value.Length -and $Element.Value[0] -ne '-' -and $Element.Extent.Text[$start - $Element.Extent.StartOffset] -ne '`'
}

# The words a native program receives from the text after PowerShell's stop-parsing token (--%), which PowerShell
# passes as written but for each %NAME%, expanded to an environment variable's value (about_Parsing): split at white
# space outside double quotes, with the quotes taken out, as the program's own argument parser reads it (its "\""
# escapes aren't read: no ask rule names a word with a quote in it). A word with a %NAME% is a
# value known only as the command runs.
function Add-PowerShellStopParsedWord {
    param(
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Text,
        # Not mandatory: Built holds $null beside each word that isn't built, which a mandatory list refuses.
        [Collections.Generic.List[string]] $Words, [Collections.Generic.List[string]] $PlainWords, [Collections.Generic.List[string]] $Built
    )

    # A word is a run of characters other than white space, where a double-quoted run, white space and all, counts
    # as one character (an unclosed quote runs to the end), as a Windows program's argument parser reads it.
    foreach ($word in [regex]::Matches($Text, '(?:"[^"]*(?:"|$)|[^\s"])+').Value) {
        $Words.Add($word.Replace('"', ''))
        $PlainWords.Add($word.Replace('"', ''))
        $variable = [regex]::Match($word, '%[^%\s]+%')
        if ($variable.Success) { $Built.Add($variable.Value) } else { $Built.Add($null) }
    }
}

# Whether a PowerShell command's argument is written out as the text it passes: a string or a number, or a parameter
# with no value or such a value. A string's own expansions are variables or code inside it, which are seen apart.
function Test-PowerShellLiteral {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    if ($Element -is [Management.Automation.Language.CommandParameterAst]) {
        return -not $Element.Argument -or (Test-PowerShellLiteral -Element $Element.Argument)
    }
    $Element -is [Management.Automation.Language.StringConstantExpressionAst] -or
    $Element -is [Management.Automation.Language.ExpandableStringExpressionAst] -or
    $Element -is [Management.Automation.Language.ConstantExpressionAst] -or
    (Test-PowerShellConstantList -Element $Element)
}

# The variables a PowerShell input fills from a command's output: an assignment or a foreach over one, and $_ in a
# switch over one, which walks its output as foreach does; a common parameter such as -OutVariable that names the
# variable a command fills; and a pipeline's Tee-Object -Variable, or Set-Variable or New-Variable after a "|", where
# each name it's given counts (its value comes from the pipe); and an assignment from a method call or code.
function Get-PowerShellFilledVariable {
    param(
        [Parameter(Mandatory)] [Management.Automation.Language.Ast] $Ast,
        [AllowEmptyCollection()] [Collections.Generic.Dictionary[string, string]] $Fixed = [Collections.Generic.Dictionary[string, string]]::new()
    )

    $filled = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    # An assignment of a value code builds from other variables or an operator ("$HOME/.ssh/id_rsa", '.e' + 'nv') fills
    # its variable too (review round 2): its value is known only as the input runs, and can be a denied file's path. A
    # string built only from variables the input set to constants is fixed text, which Resolve-PowerShellFixedWord reads.
    foreach ($assignment in $Ast.FindAll({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] }, $true)) {
        $expression = if ($assignment.Right -is [Management.Automation.Language.CommandExpressionAst]) { $assignment.Right.Expression }
        if (-not $expression -or $null -ne (Resolve-PowerShellFixedWord -Element $expression -Fixed $Fixed)) { continue }
        # An operator, unary too (-join), a cast, a parenthesis or an index builds a value too (review round 5).
        if (-not $expression.Find({ param($n) ($n -is [Management.Automation.Language.ExpandableStringExpressionAst] -and @($n.NestedExpressions).Count) -or $n -is [Management.Automation.Language.BinaryExpressionAst] -or
                    $n -is [Management.Automation.Language.UnaryExpressionAst] -or $n -is [Management.Automation.Language.ConvertExpressionAst] -or
                    $n -is [Management.Automation.Language.ParenExpressionAst] -or $n -is [Management.Automation.Language.IndexExpressionAst] }, $true)) { continue }
        foreach ($variable in $assignment.Left.FindAll({ param($v) $v -is [Management.Automation.Language.VariableExpressionAst] }, $true)) {
            [void] $filled.Add((Get-PowerShellVariableName -Variable $variable))
        }
    }
    $isCommand = { param($node) $node -is [Management.Automation.Language.CommandAst] }
    foreach ($commandAst in $Ast.FindAll($isCommand, $true)) {
        $elements = $commandAst.CommandElements
        $piped = $commandAst.Parent -is [Management.Automation.Language.PipelineAst] -and $commandAst.Parent.PipelineElements.IndexOf($commandAst) -gt 0
        $tee = $piped -and $commandAst.GetCommandName() -match '^(?i:Tee-Object|tee)$'
        $setter = $piped -and $commandAst.GetCommandName() -match '^(?i:Set-Variable|sv|New-Variable|nv)$'
        for ($i = 1; $i -lt $elements.Count; $i++) {
            $parameter = if ($elements[$i] -is [Management.Automation.Language.CommandParameterAst]) { $elements[$i].ParameterName }
            $names = $parameter -and ($parameter -match '^(?i:OutV|ov$|PipelineV|pv$|ErrorV|ev$|WarningV|wv$|InformationV|iv$)' -or ($tee -and 'Variable'.StartsWith($parameter, [StringComparison]::OrdinalIgnoreCase)))
            $value = $null
            if ($names) { $value = if ($elements[$i].Argument) { $elements[$i].Argument } elseif ($i + 1 -lt $elements.Count) { $elements[$i + 1] } }
            elseif ($setter) { $value = if ($parameter) { $elements[$i].Argument } else { $elements[$i] } }
            if ($value -is [Management.Automation.Language.StringConstantExpressionAst]) { [void] $filled.Add($value.Value.TrimStart('+')) }
        }
    }
    # Then each assignment, foreach and switch whose source holds a command or a variable already filled, until none
    # adds more, so a copy of a filled variable ($c = $b) is filled too. A foreach also fills $foreach, and a switch $_,
    # $PSItem, $Matches and $switch, from what it walks (about_Automatic_Variables).
    # A redirection to the variable: drive (> variable:b) fills that variable with the command's output.
    foreach ($redirection in $Ast.FindAll({ param($n) $n -is [Management.Automation.Language.FileRedirectionAst] }, $true)) {
        $location = $redirection.Location
        if ($location -is [Management.Automation.Language.StringConstantExpressionAst] -and $location.Value -match '\A(?i:variable):(?<name>.+)\z') { [void] $filled.Add($Matches['name']) }
    }
    $match = [Management.Automation.Language.TokenKind[]] @('Imatch', 'Cmatch', 'Inotmatch', 'Cnotmatch')
    $fills = { param($node) $node -is [Management.Automation.Language.AssignmentStatementAst] -or $node -is [Management.Automation.Language.ForEachStatementAst] -or $node -is [Management.Automation.Language.SwitchStatementAst] -or ($node -is [Management.Automation.Language.BinaryExpressionAst] -and $node.Operator -in $match) }
    # A method call fills it too: it can read a file or build a path ([IO.Path]::Combine($HOME, '.ssh')).
    $fromFilled = { param($n) (& $isCommand $n) -or $n -is [Management.Automation.Language.InvokeMemberExpressionAst] -or ($n -is [Management.Automation.Language.VariableExpressionAst] -and $filled.Contains((Get-PowerShellVariableName -Variable $n))) }
    do {
        $count = $filled.Count
        foreach ($node in $Ast.FindAll($fills, $true)) {
            $source = if ($node -is [Management.Automation.Language.AssignmentStatementAst]) { $node.Right } elseif ($node -is [Management.Automation.Language.BinaryExpressionAst]) { $node.Left } else { $node.Condition }
            if (-not $source.Find($fromFilled, $true)) { continue }
            # -match and -notmatch fill $Matches from what they match (about_Comparison_Operators).
            if ($node -is [Management.Automation.Language.BinaryExpressionAst]) { [void] $filled.Add('Matches'); continue }
            if ($node -is [Management.Automation.Language.SwitchStatementAst]) { foreach ($name in '_', 'PSItem', 'Matches', 'switch') { [void] $filled.Add($name) }; continue }
            if ($node -is [Management.Automation.Language.ForEachStatementAst]) { [void] $filled.Add('foreach') }
            $target = if ($node -is [Management.Automation.Language.ForEachStatementAst]) { $node.Variable } else { $node.Left }
            foreach ($variable in $target.FindAll({ param($v) $v -is [Management.Automation.Language.VariableExpressionAst] }, $true)) {
                [void] $filled.Add((Get-PowerShellVariableName -Variable $variable))
            }
        }
    } while ($filled.Count -ne $count)
    , $filled
}

# Whether a node is a variable that names a provider path and so reads an item when it runs (about_Variables, "Variable syntax with provider paths"):
# a drive-qualified name other than env:, such as ${C:\repo\.env} or ${function:x}. A scope ($global:x) or the
# variable: drive names an ordinary variable, and env: an environment variable, which are values, not reads.
function Test-PowerShellProviderRead {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    $Node -is [Management.Automation.Language.VariableExpressionAst] -and $Node.VariablePath.IsDriveQualified -and
    $Node.VariablePath.DriveName -ne 'env'
}

# Whether a node reads a file or calls a method with no method call or provider path in its syntax: a switch -File,
# which reads the file it names (about_Switch), or ForEach-Object (% or foreach in a pipeline) given a member's name,
# by position or -MemberName, which calls that method on each input (ForEach-Object's -MemberName).
function Test-PowerShellIndirectCall {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    if ($Node -is [Management.Automation.Language.SwitchStatementAst]) {
        return [bool] ($Node.Flags -band [Management.Automation.Language.SwitchFlags]::File)
    }
    # By its own name, its module's (Microsoft.PowerShell.Core\ForEach-Object) or an alias. A member's name the guard
    # can read and that opens, reads, runs or writes nothing by its verb (% Line, % Name) is a property or a pure
    # method, which reads no file and runs nothing.
    if ($Node -isnot [Management.Automation.Language.CommandAst] -or $Node.GetCommandName() -notmatch '(?:\A|\\)(?i:ForEach-Object)\z|\A(?:%|foreach)\z') { return $false }
    $arguments = @($Node.CommandElements | Select-Object -Skip 1)
    [bool] @($arguments | Where-Object {
            $named = $_ -is [Management.Automation.Language.CommandParameterAst] -and $_.ParameterName.Length -ge 1 -and 'MemberName'.StartsWith($_.ParameterName, [StringComparison]::OrdinalIgnoreCase)
            $value = if ($named) { $_.Argument } else { $_ }
            ($named -and -not $value) -or $value -is [Management.Automation.Language.ExpandableStringExpressionAst] -or
            $value -is [Management.Automation.Language.VariableExpressionAst] -or
            ($value -is [Management.Automation.Language.StringConstantExpressionAst] -and $value.Value -match $script:SideEffectMember)
        }).Count
}

# A member name whose verb opens, reads, copies, moves, deletes, starts, runs, writes, loads or sends something
# (OpenText, ReadToEnd, Start, Invoke): ForEach-Object given one may read a file or run a program.
$script:SideEffectMember = '\A(?i:Open|Read|Copy|Move|Replace|Delete|Remove|Start|Invoke|Kill|Create|Write|Append|Set|Execute|Run|Load|Download|Upload|Send|Save|Encrypt|Decrypt)'

# The .NET types whose static members read no file, run no program and change nothing outside the input: text,
# numbers, dates, paths as text, collections and PowerShell's parser. Without the "System." prefix, ignoring case.
$script:PureType = @(
    'regex', 'text.regularexpressions.regex', 'text.regularexpressions.regexoptions', 'math', 'string', 'char', 'convert',
    'datetime', 'datetimeoffset', 'timespan', 'timezoneinfo', 'guid', 'version', 'uri', 'io.path', 'text.encoding', 'text.utf8encoding',
    'text.stringbuilder', 'stringcomparer', 'stringcomparison', 'int', 'int32', 'int64', 'long', 'double', 'decimal', 'bool',
    'boolean', 'byte', 'bitconverter', 'array', 'collections.arraylist', 'collections.hashtable', 'linq.enumerable',
    'collections.generic.list', 'collections.generic.dictionary', 'collections.generic.hashset', 'collections.generic.sortedset',
    'collections.generic.queue', 'collections.generic.stack', 'collections.specialized.ordereddictionary',
    'globalization.cultureinfo', 'management.automation.language.parser', 'management.automation.wildcardpattern'
)

# The instance methods of strings, collections, regex matches, dates and encodings, by name, ignoring case, which
# read no file and run nothing on those types. An object of another type with a method of the same name isn't told
# apart (ADR-0077's Known limits: FileInfo.Replace replaces a file).
$script:PureMethod = @(
    'Contains', 'ContainsKey', 'ContainsValue', 'StartsWith', 'EndsWith', 'IndexOf', 'IndexOfAny', 'LastIndexOf', 'LastIndexOfAny',
    'Substring', 'Trim', 'TrimStart', 'TrimEnd', 'Split', 'Replace', 'ToLower', 'ToUpper', 'ToLowerInvariant', 'ToUpperInvariant',
    'ToString', 'Equals', 'CompareTo', 'PadLeft', 'PadRight', 'Insert', 'Remove', 'Normalize', 'Add', 'AddRange', 'Clear', 'ToArray',
    'ToCharArray', 'GetEnumerator', 'Where', 'ForEach', 'Match', 'Matches', 'IsMatch', 'GetString', 'GetBytes', 'Sort', 'Reverse',
    'Peek', 'Pop', 'Push', 'Enqueue', 'Dequeue', 'Append', 'AppendLine', 'AddDays', 'AddHours', 'AddMinutes', 'AddSeconds',
    'ToUniversalTime', 'ToLocalTime', 'GetValue', 'GetHashCode'
)

# Whether a method call reads no file and runs nothing: a static one of a type in PureType (by name, so not one held in
# a variable), but of PowerShell's parser only ParseInput (ParseFile reads a file); or an instance one by a name in
# PureMethod, written out, where .ForEach() and .Where() take only script blocks with no command in them (given a
# member's name, .ForEach('OpenText') calls it, as ForEach-Object does).
function Test-PowerShellSafeCall {
    param([Parameter(Mandatory)] [Management.Automation.Language.InvokeMemberExpressionAst] $Node)

    if ($Node.Member -isnot [Management.Automation.Language.StringConstantExpressionAst] -or -not (Test-PowerShellPlain -Node $Node)) { return $false }
    $member = $Node.Member.Value
    if (-not $Node.Static) {
        if ($member -in 'ForEach', 'Where') {
            return -not @($Node.Arguments | Where-Object { $_ -isnot [Management.Automation.Language.ScriptBlockExpressionAst] -or $_.Find({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true) }).Count
        }
        return $member -in $script:PureMethod
    }
    $type = Get-PowerShellTypeName -Node $Node.Expression
    if ($type -eq 'management.automation.language.parser') { return $member -eq 'ParseInput' }
    $type -in $script:PureType
}

# Whether a node is a static method call of [IO.File] or [IO.Directory], whose arguments name the files it reads or
# writes; the guard checks them as Get-Content's arguments.
function Test-PowerShellFileCall {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    $Node -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $Node.Static -and
    $Node.Member -is [Management.Automation.Language.StringConstantExpressionAst] -and
    (Get-PowerShellTypeName -Node $Node.Expression) -in 'io.file', 'io.directory'
}

# A type expression's name, lower case, without "System." and a generic's arguments ([List[string]] is
# collections.generic.list); $null for anything else, such as a variable holding a type.
function Get-PowerShellTypeName {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    if ($Node -isnot [Management.Automation.Language.TypeExpressionAst]) { return $null }
    $type = $Node.TypeName
    if ($type -is [Management.Automation.Language.GenericTypeName]) { $type = $type.TypeName }
    ($type.FullName -replace '\A(?i:System\.)', '').ToLowerInvariant()
}

# PowerShell's cmdlets whose arguments are never files they read, and which read, write and run nothing themselves:
# they compute, select, sort, measure, convert or print what they're given, by name or alias.
$script:NoFileCommand = @(
    'get-location', 'gl', 'pwd', 'join-path', 'split-path', 'get-date', 'out-string', 'out-null', 'select-object', 'select',
    'where-object', 'where', '?', 'foreach-object', 'foreach', '%', 'sort-object', 'sort', 'group-object', 'group',
    'measure-object', 'measure', 'convertfrom-json', 'convertto-json', 'convertfrom-stringdata', 'format-table', 'ft',
    'format-list', 'fl', 'write-output', 'echo', 'write-host', 'get-member', 'gm', 'get-unique'
)

# Whether a PowerShell command is one of NoFileCommand, by its name without a module ("Microsoft.PowerShell.Core\").
function Test-PowerShellNoFileCommand {
    param([Parameter(Mandatory)] [Management.Automation.Language.CommandAst] $CommandAst)

    $name = $CommandAst.GetCommandName()
    if (-not $name -or $CommandAst.InvocationOperator -eq 'Dot' -or (Test-PowerShellRenamed -Node $CommandAst)) { return $false }
    ($name -replace '\A.*\\', '').ToLowerInvariant() -in $script:NoFileCommand
}

# The PowerShell cmdlets that write an item, its content or its properties, or change the location, with their
# built-in aliases (about_Providers' provider cmdlets, less those that only read): any of them, given the alias: or
# function: drive, can give a command's name to another command, or make a later one do so (Set-Location alias:).
$script:ProviderWriter = '\A(?i:Set-Item|si|New-Item|ni|md|mkdir|Copy-Item|cpi|copy|cp|Move-Item|mi|move|mv|Rename-Item|rni|ren|Remove-Item|ri|rm|del|erase|rd|rmdir|Clear-Item|cli|Set-Content|sc|Add-Content|ac|Clear-Content|clc|Set-ItemProperty|sp|New-ItemProperty|Rename-ItemProperty|rnp|Copy-ItemProperty|cpp|Move-ItemProperty|mp|Remove-ItemProperty|rp|Clear-ItemProperty|clp|Set-Location|sl|cd|chdir|Push-Location|pushd|Pop-Location|popd)\z'

# A path on the Alias or Function provider's drive, by its drive name or provider-qualified
# (Microsoft.PowerShell.Core\Alias::), with the name after it: the command it renames, or nothing for the drive itself.
$script:RenameDrive = '\A(?i:(?:[\w.]+\\)?(?:alias|function))::?(?<name>.*)\z'

# What the input a node is in can rename (review round 3 and its scoped review), read from its parse: Any when it can
# give some command's name to another command; Names, the names it gives, where the input spells them; Unknown when
# it gives a name it doesn't spell. It renames by:
# - a function it defines, by the function's name;
# - Set-Alias or New-Alias, by the alias's name (-Name or the first operand), and Import-Alias, by names it doesn't
#   spell;
# - New-PSDrive, unless -PSProvider (or the second operand) is written out as another provider (FileSystem);
# - a variable on either drive (${function:Join-Path} = ...), by its name;
# - a cmdlet that writes an item or changes the location (ProviderWriter) given a path on either drive (escapes read,
#   so A`lias: counts), by the name after the drive, or by names it doesn't spell for the drive itself; and given a
#   path built as it runs, or one that comes down the pipeline, which can be on either drive, by names it doesn't spell
#   either, though only Any counts these (below).
# A string elsewhere doesn't rename (a commit message that says "function:", Get-ChildItem function:).
function Get-PowerShellRename {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    $root = $Node
    while ($root.Parent) { $root = $root.Parent }
    $rename = [pscustomobject]@{ Any = $false; Unknown = $false; Names = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase) }
    $add = { param([string] $Name) $rename.Any = $true; if ($Name) { [void] $rename.Names.Add(($Name -replace '\A(?i:global|script|local|private):', '')) } else { $rename.Unknown = $true } }
    $isVariable = { param($v) $v -is [Management.Automation.Language.VariableExpressionAst] }
    foreach ($n in $root.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -or $n -is [Management.Automation.Language.VariableExpressionAst] -or $n -is [Management.Automation.Language.CommandAst] }, $true)) {
        if ($n -is [Management.Automation.Language.FunctionDefinitionAst]) { & $add $n.Name; continue }
        if ($n -is [Management.Automation.Language.VariableExpressionAst]) {
            if ($n.VariablePath.IsDriveQualified -and $n.VariablePath.DriveName -match '\A(?i:alias|function)\z') { & $add ($n.VariablePath.UserPath -replace '\A[^:]*:', '') }
            continue
        }
        $name = $n.GetCommandName()
        if (-not $name) { continue }
        $name = $name -replace '\A.*\\', ''
        $elements = @($n.CommandElements | Select-Object -Skip 1)
        # A parameter's value by its name (a prefix of it, as PowerShell takes one), or else the operand at a place.
        $valueOf = { param([string] $Parameter, [int] $Position)
            for ($i = 0; $i -lt $elements.Count; $i++) {
                $e = $elements[$i]
                if ($e -is [Management.Automation.Language.CommandParameterAst] -and $Parameter.StartsWith($e.ParameterName, [StringComparison]::OrdinalIgnoreCase)) {
                    if ($e.Argument) { return $e.Argument }
                    if ($i + 1 -lt $elements.Count) { return $elements[$i + 1] }
                }
            }
            # The operands, past each parameter and its value: a switch these cmdlets take has none.
            $plain = @(for ($i = 0; $i -lt $elements.Count; $i++) {
                    $e = $elements[$i]
                    if ($e -is [Management.Automation.Language.CommandParameterAst]) { if (-not $e.Argument -and $e.ParameterName -notmatch '\A(?i:Force|PassThru|WhatIf|Confirm|Persist|Verbose|Debug)\z') { $i++ }; continue }
                    $e
                })
            if ($Position -lt $plain.Count) { $plain[$Position] }
        }
        $text = { param($e) if ($e -is [Management.Automation.Language.StringConstantExpressionAst] -and -not $e.Find($isVariable, $true)) { $e.Value } }
        if ($name -match '\A(?i:Set-Alias|sal|New-Alias|nal)\z') { & $add (& $text (& $valueOf 'Name' 0)); continue }
        if ($name -match '\A(?i:Import-Alias|ipal)\z') { & $add $null; continue }
        if ($name -match '\A(?i:New-PSDrive|ndr|mount)\z') {
            $provider = & $text (& $valueOf 'PSProvider' 1)
            if (-not $provider -or $provider -match '\A(?i:(?:[\w.]+\\)?(?:alias|function))\z') { & $add $null }
            continue
        }
        if ($name -notmatch $script:ProviderWriter) { continue }
        $piped = $n.Parent -is [Management.Automation.Language.PipelineAst] -and $n.Parent.PipelineElements.IndexOf($n) -gt 0
        $built = $piped -or [bool] @($elements | Where-Object { $_ -isnot [Management.Automation.Language.CommandParameterAst] -and (-not (Test-PowerShellLiteral -Element $_) -or $_.Find($isVariable, $true)) }).Count -or
            [bool] @($elements | Where-Object { $_ -is [Management.Automation.Language.CommandParameterAst] -and $_.Argument -and (-not (Test-PowerShellLiteral -Element $_.Argument) -or $_.Argument.Find($isVariable, $true)) }).Count
        if ($built) { $rename.Any = $true }
        foreach ($string in $n.FindAll({ param($s) $s -is [Management.Automation.Language.StringConstantExpressionAst] -or $s -is [Management.Automation.Language.ExpandableStringExpressionAst] }, $true)) {
            $match = [regex]::Match([string] $string.Value, $script:RenameDrive)
            if ($match.Success) { & $add $match.Groups['name'].Value.Trim('\', '/') }
        }
    }
    $rename
}

# Whether the input a node is in can give any command's name to another command (Get-PowerShellRename), or isn't
# plain (Test-PowerShellPlain). Then no name the guard trusts (NoFileCommand, the current folder's Get-Location) means
# what it says.
function Test-PowerShellRenamed {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    -not (Test-PowerShellPlain -Node $Node) -or (Get-PowerShellRename -Node $Node).Any
}

# The variables PowerShell itself sets or reads, from a clean runspace's Get-Variable (pwsh 7.7, 2026-11-30), with the
# automatic ones it sets as it runs (about_Automatic_Variables): never read as fixed text, and none an input may assign
# or read for the guard to call it plain, but for the few routine ones in PlainVariable.
$script:AutomaticVariable = @(
    '?', '^', '$', '_', 'args', 'ConfirmPreference', 'DebugPreference', 'EnabledExperimentalFeatures', 'Error',
    'ErrorActionPreference', 'ErrorView', 'Event', 'EventArgs', 'EventSubscriber', 'ExecutionContext', 'false', 'foreach',
    'FormatEnumerationLimit', 'HOME', 'Host', 'InformationPreference', 'input', 'IsCoreCLR', 'IsLinux', 'IsMacOS',
    'IsWindows', 'LASTEXITCODE', 'Matches', 'MaximumHistoryCount', 'MyInvocation', 'NestedPromptLevel', 'null',
    'OutputEncoding', 'PID', 'PROFILE', 'ProgressPreference', 'PSApplicationOutputEncoding', 'PSBoundParameters',
    'PSCmdlet', 'PSCommandPath', 'PSCulture', 'PSDebugContext', 'PSDefaultParameterValues', 'PSEdition', 'PSEmailServer',
    'PSHOME', 'PSItem', 'PSNativeCommandArgumentPassing', 'PSNativeCommandUseErrorActionPreference', 'PSScriptRoot',
    'PSSenderInfo', 'PSSessionApplicationName', 'PSSessionConfigurationName', 'PSSessionOption', 'PSStyle', 'PSUICulture',
    'PSVersionTable', 'PWD', 'Sender', 'ShellId', 'StackTrace', 'switch', 'this', 'true', 'VerbosePreference',
    'WarningPreference', 'WhatIfPreference'
)

# The automatic variables a plain input may name: read the ones PowerShell sets for a pipeline, a loop, a match or the
# last program, the environment's folders and platform, and set the preferences that only change how errors and
# output show, none of which can make a word an option or name a file.
$script:PlainVariable = @(
    '_', 'PSItem', 'true', 'false', 'null', 'LASTEXITCODE', 'Matches', 'foreach', 'switch', 'HOME', 'PWD', 'IsWindows',
    'IsLinux', 'IsMacOS', 'ErrorActionPreference', 'ProgressPreference', 'VerbosePreference', 'WarningPreference',
    'InformationPreference', 'OutputEncoding', 'PSVersionTable', 'PSNativeCommandUseErrorActionPreference', '?'
)

# The commands that set a variable, run a string or a script block as code, load code, define an alias or a drive,
# or start a job: an input that runs one isn't plain. With their built-in aliases.
$script:CodeCommand = '\A(?i:Invoke-Expression|iex|Set-Variable|set|sv|New-Variable|nv|Clear-Variable|clv|Remove-Variable|rv|Tee-Object|tee|New-PSDrive|ndr|mount|Import-Module|ipmo|Add-Type|Invoke-Command|icm|Start-Job|sajb|Start-ThreadJob|Import-Alias|ipal|Set-Alias|sal|New-Alias|nal|Set-PSBreakpoint|sbp|Register-ObjectEvent|Register-EngineEvent|New-Module|nmo)\z'

# The cmdlets, by name or built-in alias, a plain input may run besides the NoFileCommands (review round 6): they read,
# write, list or move files, change the location, print, wait or fetch, and none sets a variable, loads code,
# defines a type, a format, an alias or a drive, or runs a script block. Each one's own words are still checked
# against the ask and Read deny rules; a provider writer given a built path still stops fixed variables and renames.
$script:PlainCommand = @(
    'get-content', 'gc', 'cat', 'type', 'select-string', 'sls', 'get-childitem', 'gci', 'ls', 'dir', 'get-item', 'gi',
    'test-path', 'resolve-path', 'rvpa', 'convert-path', 'cvpa', 'get-filehash', 'format-hex', 'fhx', 'import-csv',
    'ipcsv', 'export-csv', 'epcsv', 'convertfrom-csv', 'convertto-csv', 'out-file', 'set-content', 'sc', 'add-content',
    'ac', 'clear-content', 'clc', 'new-item', 'ni', 'md', 'mkdir', 'remove-item', 'ri', 'rm', 'del', 'erase', 'rd',
    'rmdir', 'copy-item', 'cpi', 'copy', 'cp', 'move-item', 'mi', 'move', 'mv', 'rename-item', 'rni', 'ren',
    'set-location', 'sl', 'cd', 'chdir', 'push-location', 'pushd', 'pop-location', 'popd', 'get-itemproperty', 'gp',
    'write-error', 'write-warning', 'write-verbose', 'write-debug', 'write-information', 'start-sleep', 'sleep',
    'compare-object', 'compare', 'diff', 'out-host', 'oh', 'out-default', 'format-wide', 'fw', 'invoke-webrequest',
    'iwr', 'invoke-restmethod', 'irm', 'test-json', 'get-random', 'new-guid', 'get-culture', 'expand-archive',
    'compress-archive', 'select-xml', 'convertfrom-markdown', 'clear-host', 'cls', 'get-process', 'gps', 'ps'
)

# The cmdlets a plain input may hand a script block to: they run it on what comes down the pipe, and its own commands
# are each judged on their own.
$script:BlockCommand = '\A(?i:ForEach-Object|foreach|%|Where-Object|where|\?|Sort-Object|sort|Group-Object|group|Select-Object|select|Measure-Object|measure)\z'

# Whether the PowerShell input a node is in is plain (review round 5): made only of what the guard reads, so its cuts
# (a variable read as fixed text, a pure method, a command whose arguments are never files, the current folder, an
# inert word) hold in it. It isn't plain when it holds any of these, which can set a variable, rename a command, run
# code the guard doesn't see, or change how a command binds its parameters, and is then judged as origin/main judged
# it:
# - a function, a filter, a class, a data section, a trap, a using statement or a configuration;
# - a variable on a drive other than env: (variable:, function:, a provider path), a splatted one (@h), or one
#   PowerShell itself sets that isn't a routine one (PlainVariable): $ExecutionContext, $PSDefaultParameterValues,
#   $Error, $Host;
# - an assignment to anything but a plain variable (a property, an index), or to an automatic variable;
# - a command named only as it runs (& $c), dot-sourced, or one that sets variables, runs code, loads it or defines
#   aliases and drives (CodeCommand), or given a common parameter that names a variable (-OutVariable);
# - a string whose value (escapes read) is a path on the Variable, Alias or Function provider, by its drive or
#   provider-qualified;
# - a script block anywhere but as an argument of a cmdlet that runs it on the pipe (BlockCommand) or of .ForEach()
#   or .Where(), so none reaches a delegate or an engine hook;
# - a cast to a type outside PureType (a delegate, [IO.FileInfo]) or a static member of one that isn't called
#   (a method group: [IO.File]::ReadAllText).
function Test-PowerShellPlain {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    $root = $Node
    while ($root.Parent) { $root = $root.Parent }
    $cached = $null
    if ($script:PlainCache.TryGetValue($root, [ref] $cached)) { return [bool] $cached }
    $plain = -not $root.Find({ param($n)
            if ($n -is [Management.Automation.Language.FunctionDefinitionAst] -or $n -is [Management.Automation.Language.DataStatementAst] -or
                $n -is [Management.Automation.Language.TrapStatementAst] -or $n -is [Management.Automation.Language.TypeDefinitionAst] -or
                $n -is [Management.Automation.Language.UsingStatementAst] -or $n.GetType().Name -in 'ConfigurationDefinitionAst', 'DynamicKeywordStatementAst') { return $true }
            if ($n -is [Management.Automation.Language.VariableExpressionAst]) {
                if ($n.Splatted) { return $true }
                if ($n.VariablePath.IsDriveQualified) { return $n.VariablePath.DriveName -notmatch '\A(?i:env)\z' }
                $name = Get-PowerShellVariableName -Variable $n
                return $name -in $script:AutomaticVariable -and $name -notin $script:PlainVariable
            }
            if ($n -is [Management.Automation.Language.AssignmentStatementAst]) {
                if ($n.Left -isnot [Management.Automation.Language.VariableExpressionAst]) { return $true }
                return (Get-PowerShellVariableName -Variable $n.Left) -in $script:AutomaticVariable -and (Get-PowerShellVariableName -Variable $n.Left) -notmatch '\A(?i:ErrorActionPreference|ProgressPreference|VerbosePreference|WarningPreference|InformationPreference|OutputEncoding|PSNativeCommandUseErrorActionPreference)\z'
            }
            if ($n -is [Management.Automation.Language.CommandAst]) {
                $name = $n.GetCommandName()
                if (-not $name -or $n.InvocationOperator -eq 'Dot') { return $true }
                $bare = $name -replace '\A.*\\', ''
                if ($bare -match $script:CodeCommand) { return $true }
                # Only a command the guard knows (review round 6: Update-TypeData turns a pure method into code): a
                # program, a NoFileCommand, or one in PlainCommand. A script runs in the input's own session and can set
                # its variables or a global alias (review round 7), so it isn't one; pwsh -File runs it apart.
                if ($bare -match '[\\/]|\.psm?1\z' -or -not ((Test-PowerShellProgram -CommandAst $n) -or $bare.ToLowerInvariant() -in $script:NoFileCommand -or $bare.ToLowerInvariant() -in $script:PlainCommand)) { return $true }
                return [bool] @($n.CommandElements | Where-Object { $_ -is [Management.Automation.Language.CommandParameterAst] -and $_.ParameterName -match '\A(?i:OutV|ov\z|PipelineV|pv\z|ErrorV|ev\z|WarningV|wv\z|InformationV|iv\z)' }).Count
            }
            if ($n -is [Management.Automation.Language.StringConstantExpressionAst] -or $n -is [Management.Automation.Language.ExpandableStringExpressionAst]) {
                return [string] $n.Value -match '\A(?i:(?:[\w.]+\\)?(?:variable|alias|function))::?'
            }
            if ($n -is [Management.Automation.Language.ScriptBlockExpressionAst]) {
                $parent = $n.Parent
                if ($parent -is [Management.Automation.Language.CommandParameterAst]) { $parent = $parent.Parent }
                if ($parent -is [Management.Automation.Language.CommandAst]) { return -not ($parent.GetCommandName() -and ($parent.GetCommandName() -replace '\A.*\\', '') -match $script:BlockCommand) }
                return -not ($parent -is [Management.Automation.Language.InvokeMemberExpressionAst] -and -not $parent.Static -and $parent.Member -is [Management.Automation.Language.StringConstantExpressionAst] -and $parent.Member.Value -in 'ForEach', 'Where')
            }
            if ($n -is [Management.Automation.Language.ConvertExpressionAst]) {
                $type = $n.Type.TypeName
                while ($type -is [Management.Automation.Language.ArrayTypeName]) { $type = $type.ElementType }
                if ($type -is [Management.Automation.Language.GenericTypeName]) { $type = $type.TypeName }
                $typeName = ($type.FullName -replace '\A(?i:System\.)', '').ToLowerInvariant()
                # [ref] lets a method set a variable, which Get-PowerShellFixedVariable already refuses to read as fixed.
                return $typeName -notin $script:PureType -and $typeName -notin 'pscustomobject', 'ordered', 'object', 'ref'
            }
            if ($n -is [Management.Automation.Language.MemberExpressionAst] -and $n.Static -and $n -isnot [Management.Automation.Language.InvokeMemberExpressionAst] -and
                -not ($n.Parent -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Parent.Expression -eq $n)) {
                return (Get-PowerShellTypeName -Node $n.Expression) -notin $script:PureType
            }
            $false
        }, $true)
    $script:PlainCache.AddOrUpdate($root, $plain)
    $plain
}

# Each input's Test-PowerShellPlain, by its parse, so one input's many checks read it once.
$script:PlainCache = [Runtime.CompilerServices.ConditionalWeakTable[object, object]]::new()

# Whether code only computes a value: every command in it is a NoFileCommand, it redirects nothing to a file, and it
# calls no [IO.File] or [IO.Directory] member that writes, moves or deletes. Its method calls and its commands' words
# are checked apart, as everywhere in the input.
function Test-PowerShellComputeOnly {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    -not $Node.Find({ param($inner)
            ($inner -is [Management.Automation.Language.CommandAst] -and -not (Test-PowerShellNoFileCommand -CommandAst $inner)) -or
            $inner -is [Management.Automation.Language.FileRedirectionAst] -or
            ((Test-PowerShellFileCall -Node $inner) -and $inner.Member.Value -notin $script:FileReadMember)
        }, $true)
}

# Whether a node is the current folder: (Get-Location), (gl), (pwd), or the same with .Path, which the guard reads
# as ".".
function Test-PowerShellLocation {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    if ($Node -is [Management.Automation.Language.MemberExpressionAst] -and -not $Node.Static -and
        $Node.Member -is [Management.Automation.Language.StringConstantExpressionAst] -and $Node.Member.Value -eq 'Path') { $Node = $Node.Expression }
    if ($Node -isnot [Management.Automation.Language.ParenExpressionAst] -or $Node.Pipeline -isnot [Management.Automation.Language.PipelineAst] -or (Test-PowerShellRenamed -Node $Node)) { return $false }
    $elements = @($Node.Pipeline.PipelineElements)
    $elements.Count -eq 1 -and $elements[0] -is [Management.Automation.Language.CommandAst] -and
    @($elements[0].CommandElements).Count -eq 1 -and $elements[0].GetCommandName() -in 'Get-Location', 'gl', 'pwd'
}

# PowerShell's built-in aliases on Windows that name cmdlets outside NoFileCommand (Get-Alias in PowerShell 7), so a
# command by one of these names is a cmdlet, not a program, wherever the guard runs: where an alias such as cat isn't
# defined, the guard only asks more.
$script:CmdletAlias = @(
    'ac', 'cat', 'cd', 'chdir', 'clc', 'cli', 'clp', 'clv', 'copy', 'cp', 'cpi', 'cpp', 'cvpa', 'del', 'diff', 'dir',
    'epcsv', 'erase', 'fc', 'fhx', 'gal', 'gc', 'gci', 'gcm', 'gi', 'gp', 'gpv', 'gv', 'icm', 'iex', 'ii', 'ipcsv', 'ipmo',
    'irm', 'iwr', 'ls', 'md', 'mi', 'move', 'mv', 'nal', 'ni', 'nv', 'popd', 'pushd', 'rd', 'ren', 'ri', 'rm', 'rmdir',
    'rni', 'rnp', 'rp', 'rv', 'rvpa', 'sal', 'saps', 'sc', 'si', 'sl', 'sls', 'sp', 'start', 'sv', 'tee', 'type', 'write'
)

# Whether a PowerShell command runs a program rather than a cmdlet, a function or an alias: a name that isn't
# Verb-Noun, a script, a NoFileCommand or a CmdletAlias, invoked by that name.
function Test-PowerShellProgram {
    param([Parameter(Mandatory)] [Management.Automation.Language.CommandAst] $CommandAst)

    $name = $CommandAst.GetCommandName()
    if (-not $name -or $CommandAst.InvocationOperator -eq 'Dot') { return $false }
    $name = $name -replace '\A.*\\(?=[^\\]+\z)', '' -replace '(?i)\.exe\z', ''
    if (Test-PowerShellCommandName -Name $name) { return $false }
    $name.ToLowerInvariant() -notin @($script:NoFileCommand) + @($script:CmdletAlias)
}

# The pipeline element that gives a cmdlet the file it reads (review round 2), which no word of the cmdlet's own names:
# a cmdlet after a "|" binds what comes down the pipe to its own parameters (about_Pipelines). By how each reader
# binds it (each one's parameter metadata in PowerShell 7):
# - Copy-Item, Move-Item, Import-Csv and Import-Clixml take -Path from a plain string (ValueFromPipeline), so any
#   element before one can name its file, a program's line of text too;
# - Get-Content takes -Path or -LiteralPath only from an object's Path or PSPath property (ValueFromPipelineByPropertyName),
#   which a program's text doesn't have, so the first element before it that isn't a program (a cmdlet's objects, or
#   a value code computes: [pscustomobject]@{ Path = '.env' });
# - Select-String and Format-Hex read the file a FileInfo object stands for, and match or show any other input as
#   text, so the first element before one that lists items (Get-ChildItem or Get-Item, in it or in a variable such a
#   command filled; ListedVariable).
# $null for any other cmdlet, a program, or a command no "|" feeds. The lists are fixed: looking a command up as the
# guard runs could import a module, which runs its code.
function Get-PowerShellPipedItem {
    param(
        [Parameter(Mandatory)] [Management.Automation.Language.CommandAst] $CommandAst,
        [AllowEmptyCollection()] [Collections.Generic.HashSet[string]] $Listed = [Collections.Generic.HashSet[string]]::new(),
        [AllowEmptyCollection()] [Collections.Generic.Dictionary[string, string]] $Fixed = [Collections.Generic.Dictionary[string, string]]::new()
    )

    $pipeline = $CommandAst.Parent
    if ($pipeline -isnot [Management.Automation.Language.PipelineAst]) { return $null }
    $at = $pipeline.PipelineElements.IndexOf($CommandAst)
    $name = $CommandAst.GetCommandName()
    if ($at -lt 1 -or -not $name -or $CommandAst.InvocationOperator -eq 'Dot') { return $null }
    $name = ($name -replace '\A.*\\', '').ToLowerInvariant()
    $before = @($pipeline.PipelineElements | Select-Object -First $at)
    # A cmdlet the input renames, by a name it spells or one it doesn't, may read what it's given. A path built as it
    # runs doesn't count here: routine inputs make folders that way and pipe to Out-Null (New-Item -Force "$d\x" |
    # Out-Null), and origin/main's guard didn't ask for a piped cmdlet either (ADR-0077's Known limits).
    $rename = Get-PowerShellRename -Node $CommandAst
    if ($rename.Unknown -or $rename.Names.Contains($name)) { return $before[0] }
    $giver = $null
    if ($name -in $script:PipedPathReader) { $giver = $before[0] }
    elseif ($name -in 'get-content', 'gc', 'cat', 'type') {
        $giver = @($before | Where-Object { $_ -isnot [Management.Automation.Language.CommandAst] -or -not (Test-PowerShellProgram -CommandAst $_) }) | Select-Object -First 1
    }
    elseif ($name -in 'select-string', 'sls', 'format-hex', 'fhx') {
        # What lists items, in it or in a variable such a command filled, and any other cmdlet but a NoFileCommand,
        # Get-Content or a script, whose objects can carry a file's PSPath (Get-ItemProperty; review round 5).
        $lists = { param($n) ($n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -and ($n.GetCommandName() -replace '\A.*\\', '').ToLowerInvariant() -in $script:ItemLister) -or
            ($n -is [Management.Automation.Language.VariableExpressionAst] -and $Listed.Contains((Get-PowerShellVariableName -Variable $n))) }
        $gives = { param($e) $e -is [Management.Automation.Language.CommandAst] -and -not (Test-PowerShellProgram -CommandAst $e) -and -not (Test-PowerShellNoFileCommand -CommandAst $e) -and
            $e.GetCommandName() -and ($e.GetCommandName() -replace '\A.*\\', '') -notmatch '\A(?i:Get-Content|gc|cat|type)\z|[\\/]|\.psm?1\z' }
        $giver = @($before | Where-Object { $_.Find($lists, $true) -or (& $gives $_) }) | Select-Object -First 1
    }
    if (-not $giver) { return $null }
    # A pipe that starts with a lister (Get-ChildItem or Get-Item, or a variable one filled), with only NoFileCommands
    # or Get-Content between it and the reader, reads the tree the lister lists: the deny rules check that tree, as
    # grep -r's (review rounds 5 and 6), instead of asking. A lister the guard can't read in full leaves the pipe as
    # origin/main judged it (AsOnMain): no ask for the pipe, and no exception for code in it.
    $first = $before[0]
    $isLister = ($first -is [Management.Automation.Language.CommandAst] -and $first.GetCommandName() -and ($first.GetCommandName() -replace '\A.*\\', '').ToLowerInvariant() -in $script:ItemLister) -or
        ($first -is [Management.Automation.Language.CommandExpressionAst] -and $first.Expression -is [Management.Automation.Language.VariableExpressionAst] -and $Listed.Contains((Get-PowerShellVariableName -Variable $first.Expression)))
    if ($giver -ne $first -or -not $isLister) { return $giver }
    # Between them, only what passes the lister's own objects on (review round 7: ForEach-Object can make an object that
    # names any file), in a plain input.
    $between = @($before | Select-Object -Skip 1 | Where-Object { -not (Test-PowerShellPassThrough -Element $_) })
    if ($between.Count -or -not (Test-PowerShellPlain -Node $CommandAst)) { return $giver }
    $tree = Get-PowerShellListerTree -Element $first -Fixed $Fixed
    if ($null -eq $tree) { return [pscustomobject]@{ AsOnMain = $true } }
    [pscustomobject]@{ TreeRead = $tree }
}

# Whether a pipeline element passes on the objects it's given without making new ones (review round 7): Where-Object,
# Sort-Object or Get-Unique, Select-Object with no -Property, -ExpandProperty or property operand (only -First, -Last,
# -Skip, -Unique and the like, by their full names), or Get-Content, which reads the files the objects stand for.
function Test-PowerShellPassThrough {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    if ($Element -isnot [Management.Automation.Language.CommandAst] -or -not $Element.GetCommandName() -or $Element.InvocationOperator -eq 'Dot') { return $false }
    $name = ($Element.GetCommandName() -replace '\A.*\\', '').ToLowerInvariant()
    if ($name -in 'where-object', 'where', '?', 'sort-object', 'sort', 'get-unique', 'get-content', 'gc', 'cat', 'type') { return $true }
    if ($name -notin 'select-object', 'select') { return $false }
    $elements = @($Element.CommandElements | Select-Object -Skip 1)
    for ($i = 0; $i -lt $elements.Count; $i++) {
        $e = $elements[$i]
        if ($e -isnot [Management.Automation.Language.CommandParameterAst] -or $e.ParameterName -notmatch '\A(?i:First|Last|Skip|SkipLast|Unique|CaseInsensitive|Wait)\z') { return $false }
        if (-not $e.Argument -and $e.ParameterName -match '\A(?i:First|Last|Skip|SkipLast)\z') { $i++ }
    }
    $true
}

# The parameters of the listers (ItemLister), from Get-Command's metadata in pwsh 7.7, with their aliases: v takes a
# value, s is a switch, x is one the guard doesn't read (its lister is left as on origin/main). The FileSystem
# provider's own parameters (Attributes, Directory, File, Hidden, ReadOnly, System, FollowSymlink) are dynamic: a
# prefix that also starts a static one is the static one, as PowerShell binds it (gci -r is -Recurse).
$script:ListerParameter = @{
    'get-childitem' = @{ Path = 'v'; LiteralPath = 'v'; Filter = 'v'; Include = 'v'; Exclude = 'v'; Recurse = 's'; Depth = 'v'; Force = 's'; Name = 's'; Verbose = 's'; Debug = 's'; ErrorAction = 'v'; WarningAction = 'v'; InformationAction = 'v'; ProgressAction = 'v'; OutBuffer = 'v' }
    'get-item'      = @{ Path = 'v'; LiteralPath = 'v'; Filter = 'v'; Include = 'v'; Exclude = 'v'; Force = 's'; Verbose = 's'; Debug = 's'; ErrorAction = 'v'; WarningAction = 'v'; InformationAction = 'v'; ProgressAction = 'v'; OutBuffer = 'v'; Stream = 'x'; Credential = 'x' }
}
$script:ListerDynamicParameter = @{ Attributes = 'v'; FollowSymlink = 's'; Directory = 's'; File = 's'; Hidden = 's'; ReadOnly = 's'; System = 's' }
$script:ListerParameterAlias = @{ LP = 'LiteralPath'; PSPath = 'LiteralPath'; ea = 'ErrorAction'; wa = 'WarningAction'; infa = 'InformationAction'; proga = 'ProgressAction'; ob = 'OutBuffer'; vb = 'Verbose'; db = 'Debug'; ad = 'Directory'; af = 'File'; ah = 'Hidden'; ar = 'ReadOnly'; as = 'System' }

# A lister's parameter by the name it's given, as PowerShell binds it: an exact name or alias, else the one static
# parameter the name begins, else the one dynamic one; $null when none or more than one.
function Resolve-PowerShellListerParameter {
    param([Parameter(Mandatory)] [string] $Lister, [Parameter(Mandatory)] [string] $Name)

    $static = $script:ListerParameter[$Lister]
    $dynamic = if ($Lister -eq 'get-childitem') { $script:ListerDynamicParameter } else { @{} }
    foreach ($table in $static, $dynamic) { foreach ($key in $table.Keys) { if ($key -ieq $Name) { return $key } } }
    foreach ($alias in $script:ListerParameterAlias.Keys) {
        $target = $script:ListerParameterAlias[$alias]
        if ($alias -ieq $Name -and ($static.ContainsKey($target) -or $dynamic.ContainsKey($target))) { return $target }
    }
    foreach ($table in $static, $dynamic) {
        $begun = @($table.Keys | Where-Object { $_.StartsWith($Name, [StringComparison]::OrdinalIgnoreCase) })
        if ($begun.Count -eq 1) { return $begun[0] }
        if ($begun.Count -gt 1) { return $null }
    }
    $null
}

# The words of a search that reads the tree a lister lists, for the Read deny rules to check, from a pipeline element
# that is Get-ChildItem or Get-Item (ItemLister), or a variable the input sets once to such a lister's output alone;
# $null when the guard can't read it in full: a parameter it doesn't know or can't tell, a value that isn't written-out
# text or a fixed variable, or a glob in a path. Its paths are -Path, -LiteralPath or its first operand ("." when
# none); each -Filter or -Include (Get-ChildItem's second operand) gives <path>/**/<filter>, which the deny check
# matches by name below the folder, with -Recurse or without (a superset); with neither, the path itself, read as a
# tree.
function Get-PowerShellListerTree {
    param(
        [Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element,
        [AllowEmptyCollection()] [Collections.Generic.Dictionary[string, string]] $Fixed = [Collections.Generic.Dictionary[string, string]]::new()
    )

    $lister = $Element
    if ($Element -is [Management.Automation.Language.CommandExpressionAst] -and $Element.Expression -is [Management.Automation.Language.VariableExpressionAst]) {
        $root = $Element
        while ($root.Parent) { $root = $root.Parent }
        $variableName = Get-PowerShellVariableName -Variable $Element.Expression
        $sets = @($root.FindAll({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left -is [Management.Automation.Language.VariableExpressionAst] -and (Get-PowerShellVariableName -Variable $n.Left) -eq $variableName }, $true))
        if ($sets.Count -ne 1 -or $sets[0].Right -isnot [Management.Automation.Language.PipelineAst] -or @($sets[0].Right.PipelineElements).Count -ne 1) { return $null }
        $lister = $sets[0].Right.PipelineElements[0]
    }
    if ($lister -isnot [Management.Automation.Language.CommandAst] -or -not $lister.GetCommandName()) { return $null }
    $listerName = ($lister.GetCommandName() -replace '\A.*\\', '').ToLowerInvariant()
    if ($listerName -in 'gci', 'ls', 'dir') { $listerName = 'get-childitem' } elseif ($listerName -eq 'gi') { $listerName = 'get-item' }
    if (-not $script:ListerParameter.ContainsKey($listerName)) { return $null }
    # A value as text: a string, a variable the input set to a constant, or a list of those.
    $one = { param($x) if ($x -is [Management.Automation.Language.StringConstantExpressionAst]) { $x.Value } else { Resolve-PowerShellFixedWord -Element $x -Fixed $Fixed } }
    $text = { param($e)
        $parts = @(if ($e -is [Management.Automation.Language.ArrayLiteralAst]) { $e.Elements } else { $e })
        $values = @(foreach ($part in $parts) { & $one $part })
        if ($values.Count -ne $parts.Count -or @($values | Where-Object { $null -eq $_ }).Count) { return $null }
        , $values
    }
    $paths = [Collections.Generic.List[string]]::new()
    $filters = [Collections.Generic.List[string]]::new()
    $operand = 0
    $elements = @($lister.CommandElements | Select-Object -Skip 1)
    for ($i = 0; $i -lt $elements.Count; $i++) {
        $e = $elements[$i]
        if ($e -is [Management.Automation.Language.CommandParameterAst]) {
            $parameter = Resolve-PowerShellListerParameter -Lister $listerName -Name $e.ParameterName
            if (-not $parameter) { return $null }
            $kind = if ($script:ListerParameter[$listerName].ContainsKey($parameter)) { $script:ListerParameter[$listerName][$parameter] } else { $script:ListerDynamicParameter[$parameter] }
            if ($kind -eq 'x') { return $null }
            if ($kind -eq 's') {
                # A switch, or its value joined to it (-Recurse:$true).
                if ($e.Argument -and -not (Test-PowerShellLiteral -Element $e.Argument)) { return $null }
                continue
            }
            $value = if ($e.Argument) { $e.Argument } elseif ($i + 1 -lt $elements.Count) { $i++; $elements[$i] }
            if ($null -eq $value) { return $null }
            $values = & $text $value
            if ($null -eq $values) { return $null }
            if ($parameter -in 'Filter', 'Include') { $filters.AddRange([string[]] $values) }
            elseif ($parameter -in 'Path', 'LiteralPath') { $paths.AddRange([string[]] $values) }
            continue
        }
        $values = & $text $e
        if ($null -eq $values) { return $null }
        if ($operand -eq 0) { $paths.AddRange([string[]] $values) } elseif ($operand -eq 1 -and $listerName -eq 'get-childitem') { $filters.AddRange([string[]] $values) } else { return $null }
        $operand++
    }
    if (-not $paths.Count) { $paths.Add('.') }
    # A glob in a path names folders the guard doesn't list (review round 6: Get-Item ~/.ssh/*), and a provider-
    # qualified path (FileSystem::C:\…) one it doesn't read; a filter with Windows' own wildcards (<, >, ") or a folder
    # in it matches names the guard's patterns don't (review round 7).
    if (@($paths | Where-Object { $_ -match '[*?\[]|::' }).Count -or @($filters | Where-Object { $_ -match '[<>"/\\]' }).Count) { return $null }
    # Select-String's first operand is its pattern, which the deny check skips; the paths after it are files.
    $words = [Collections.Generic.List[string]]::new([string[]] @('Select-String', '.'))
    foreach ($path in $paths) {
        $folder = $path.Replace('\', '/').TrimEnd('/')
        if (-not $folder) { $folder = '/' }
        if (-not $filters.Count) { $words.Add($path); continue }
        foreach ($filter in $filters) { $words.Add("$folder/**/$filter") }
    }
    , $words.ToArray()
}

# The cmdlets that take -Path from a plain string in the pipeline (ValueFromPipeline) and read, copy or move the file it
# names, with their built-in aliases.
$script:PipedPathReader = @('copy-item', 'copy', 'cp', 'cpi', 'move-item', 'move', 'mv', 'mi', 'import-csv', 'ipcsv', 'import-clixml')

# The cmdlets that list items as FileInfo objects, with their built-in aliases.
$script:ItemLister = @('get-childitem', 'gci', 'ls', 'dir', 'get-item', 'gi')

# The variables a PowerShell input fills from a command that lists items (ItemLister), by an assignment or a foreach
# over its output, so a later "$v | Select-String" reads the files they stand for.
function Get-PowerShellListedVariable {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Ast)

    $listed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $lists = { param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.GetCommandName() -and ($n.GetCommandName() -replace '\A.*\\', '').ToLowerInvariant() -in $script:ItemLister }
    foreach ($node in $Ast.FindAll({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -or $n -is [Management.Automation.Language.ForEachStatementAst] }, $true)) {
        $source = if ($node -is [Management.Automation.Language.AssignmentStatementAst]) { $node.Right } else { $node.Condition }
        if (-not $source.Find($lists, $true)) { continue }
        $target = if ($node -is [Management.Automation.Language.AssignmentStatementAst]) { $node.Left } else { $node.Variable }
        foreach ($variable in $target.FindAll({ param($v) $v -is [Management.Automation.Language.VariableExpressionAst] }, $true)) { [void] $listed.Add((Get-PowerShellVariableName -Variable $variable)) }
    }
    # The comma keeps an empty set a set: PowerShell would otherwise unroll it to nothing.
    , $listed
}

# The [IO.File] and [IO.Directory] members that only read or list: any other one writes, moves or deletes.
$script:FileReadMember = @(
    'ReadAllText', 'ReadAllLines', 'ReadLines', 'ReadAllBytes', 'ReadAllTextAsync', 'ReadAllLinesAsync', 'OpenText', 'OpenRead',
    'Exists', 'GetAttributes', 'GetLastWriteTime', 'GetLastWriteTimeUtc', 'GetCreationTime', 'GetCreationTimeUtc',
    'GetLastAccessTime', 'GetFiles', 'GetDirectories', 'GetFileSystemEntries', 'EnumerateFiles', 'EnumerateDirectories',
    'EnumerateFileSystemEntries'
)

# A variable's name without its scope ($script:f is f); a drive-qualified one keeps its drive ($env:F).
function Get-PowerShellVariableName {
    param([Parameter(Mandatory)] [Management.Automation.Language.VariableExpressionAst] $Variable)

    $Variable.VariablePath.UserPath -replace '^(?i:global|local|script|private|using|variable):', ''
}

# One argument of a PowerShell command with its variables taken out, as if each were empty: a string's nested
# expressions removed ("--for${null}ce" is "--force"), and $null for an argument that is only a variable. A list of
# plain strings is its text as written, the other way a native program may get it (Test-PowerShellConstantList).
function ConvertTo-PowerShellPlainWord {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    if ($Element -is [Management.Automation.Language.VariableExpressionAst]) { return $null }
    if (Test-PowerShellConstantList -Element $Element) { return $Element.Extent.Text }
    if ($Element -is [Management.Automation.Language.ExpandableStringExpressionAst]) {
        $value = $Element.Value
        foreach ($nested in $Element.NestedExpressions) { $value = $value.Replace($nested.Extent.Text, '') }
        return $value
    }
    ConvertTo-PowerShellWord -Element $Element
}

# The parts of a PowerShell command that compute a value when it runs: ( ), @( ), $( ) (in a string too) and { }.
# Any command can sit inside one, and Claude Code's docs don't say it checks commands there, so a wide allow such as
# "git commit *" would cover whatever they hold, so code there asks, but for code that only computes, given to a
# command whose arguments are never files (Test-PowerShellNoFileCommand). A value built from expressions
# ('--for'+'ce') is no easier to read.
$script:ComputedArgumentAst = @(
    [Management.Automation.Language.ParenExpressionAst], [Management.Automation.Language.ArrayExpressionAst],
    [Management.Automation.Language.SubExpressionAst], [Management.Automation.Language.ScriptBlockExpressionAst]
)

# Whether a command name is PowerShell's own (a Verb-Noun cmdlet or function, or a .ps1 or .psm1 script), which binds
# "-fd" to one parameter, rather than a native program such as git or gh, which may read it as "-f -d".
function Test-PowerShellCommandName {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Name)

    $Name -match '\.psm?1$' -or $Name -match '^[A-Za-z]+-[A-Za-z0-9]+$'
}

# Each simple command in a Bash command line, with the words it receives: POSIX token recognition (XCU 2.3) and quote
# removal (2.6.7), plus Bash's $'...' and $"..." quoting. The commands inside $( ), backquotes, <( ), >( ) and an
# unquoted heredoc's body come out as commands of their own. Expansions ($x, ${x}, $((...)), a substitution's own
# text) stay as written in Words, since their values are known only when the command runs, and are taken out in
# PlainWords (an unset variable is empty). Built, beside each word, names what makes it a value Bash builds when it
# runs (or $null): a brace expansion, ${...} with an operator, $((...)), a $( ) or backquote substitution other than cat
# reading a quoted heredoc (whose output is fixed text), or a variable, whose value comes from this input or the environment. Redirections and heredoc
# bodies aren't words. Throws when a quote, substitution or parenthesis isn't closed, since Bash won't run that either.
# Bash runs nothing inside an argument that Claude Code doesn't check: its rules apply inside a substitution.
# A variable the input's first commands set to fixed text (Get-BashFixedVariable) is read as that text, and Inert,
# beside each word, says whether a built word's value can't be an option or a refspec (Set-BashInertWord).
function Get-BashCommand {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Command)

    $reader = New-BashReader -Text $Command -Commands ([Collections.Generic.List[object]]::new())
    Read-BashList -Reader $reader -Close ''
    $fixed = Get-BashFixedVariable -Command $Command -Commands $reader.Commands
    if ($fixed.Count) {
        $reader = New-BashReader -Text $Command -Commands ([Collections.Generic.List[object]]::new()) -Fixed $fixed
        Read-BashList -Reader $reader -Close ''
    }
    Set-BashInertWord -Command $Command -Commands $reader.Commands
    $reader.Commands
}

function New-BashReader {
    param(
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Text, [Parameter(Mandatory)] [AllowEmptyCollection()] [Collections.Generic.List[object]] $Commands,
        [hashtable] $Fixed = @{}
    )

    [pscustomobject]@{ Text = $Text; Index = 0; Commands = $Commands; Heredocs = [Collections.Generic.List[object]]::new(); ListAdded = $false; Fixed = $Fixed }
}

# Whether a Bash input can name IFS (review round 6): its text with every quote and backslash taken out, as Bash's
# quote removal does before it reads a name (declare I''FS=,, I\FS), holds IFS as a word; or it holds a $'…' string,
# whose escapes can spell any name ($'I\x46S').
function Test-BashNamesIfs {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Command)

    # Also a $"…" string and a line continuation, which Bash takes out before it reads a name (I$""FS, I\<newline>FS),
    # and an array subscript built from an expansion, which Bash evaluates as arithmetic that can assign any name
    # (a=( [$x$y=3]=1 ), [[ -v a[$x$y=3] ]]; review round 7).
    $Command.Contains("`$'") -or $Command.Contains('$"') -or $Command -match '\\\r?\n' -or $Command -match '(?:\w|\(\s*)\[[^\]]*\$' -or
    ($Command -replace '[''"\\]', '') -match '(?<![A-Za-z0-9_])IFS(?![A-Za-z0-9_])'
}

# The variables Bash sets or changes itself as it runs (Bash's manual, "Shell Variables" and "Special Parameters"), so
# none holds what an assignment gave it: $_ is the last command's last argument, OLDPWD the folder cd left, and the
# rest are counters, clocks or Bash's own state. Every BASH_ name counts too.
$script:BashOwnVariable = @(
    '_', 'IFS', 'OLDPWD', 'PWD', 'RANDOM', 'SRANDOM', 'SECONDS', 'LINENO', 'EPOCHSECONDS', 'EPOCHREALTIME', 'BASHPID',
    'PPID', 'UID', 'EUID', 'GROUPS', 'FUNCNAME', 'PIPESTATUS', 'REPLY', 'OPTARG', 'OPTIND', 'HISTCMD', 'COLUMNS', 'LINES',
    'DIRSTACK', 'SHLVL', 'COMP_WORDS', 'COMP_CWORD', 'COMP_LINE', 'COMP_POINT', 'MAPFILE', 'HOSTNAME', 'HOSTTYPE',
    'MACHTYPE', 'OSTYPE'
)

# The variables a Bash input's first commands set to fixed text, by name, with their values: each NAME=value (or
# export NAME=value) in the run of commands at the input's start that only assign or cd to fixed text, joined by ";",
# "&&" or a line break, so each runs before anything else (an assignment always succeeds). A value is fixed text when
# it's single-quoted, double-quoted with no $, backquote, backslash or !, or plain with none of those, no quote, no
# space, no ~ (an assignment expands it) and no glob or brace. A name counts only when no later command could set it
# (Test-BashSetsName). A function from the environment that sets it isn't seen (ADR-0077's Known limits). In an input
# that names IFS, no value is read as fixed, since Bash splits an unquoted one at IFS's characters (review round 5:
# IFS=,; r=reset,--hard; git $r); nor is a variable Bash sets itself (BashOwnVariable).
function Get-BashFixedVariable {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Command, [Parameter(Mandatory)] [AllowEmptyCollection()] [Collections.Generic.List[object]] $Commands)

    $fixed = @{}
    if (Test-BashNamesIfs -Command $Command) { return $fixed }
    $value = '(?:''[^'']*''|"[^"$`\\!]*"|[^\s;&|<>()$`"''\\~*?\[\]{}!#]*)'
    $assignment = "(?<name>[A-Za-z_][A-Za-z0-9_]*)=(?<value>$value)"
    $item = "\G[ \t]*(?:cd[ \t]+$value|(?:export[ \t]+)?(?<set>$assignment(?:[ \t]+$assignment)*))[ \t]*(?:;|&&|\r?\n)"
    $at = 0
    $count = 0
    $assigned = [Collections.Generic.List[object]]::new()
    while ($true) {
        $match = [regex]::new($item).Match($Command, $at)
        if (-not $match.Success -or $match.Length -eq 0) { break }
        $count++
        for ($k = 0; $k -lt $match.Groups['name'].Captures.Count; $k++) {
            $assigned.Add([pscustomobject]@{ Name = $match.Groups['name'].Captures[$k].Value; Value = $match.Groups['value'].Captures[$k].Value })
        }
        $at = $match.Index + $match.Length
    }
    if (-not $assigned.Count) { return $fixed }
    # The commands after the run: those the run's items made come first, one each.
    $later = @($Commands | Select-Object -Skip $count)
    foreach ($one in $assigned) {
        if ($one.Name -cin $script:BashOwnVariable -or $one.Name -cmatch '\ABASH_') { continue }
        $text = $one.Value
        if ($text.Length -ge 2 -and $text[0] -in "'", '"') { $text = $text.Substring(1, $text.Length - 2) }
        $fixed[$one.Name] = $text
    }
    foreach ($name in @($fixed.Keys)) { if (Test-BashSetsName -Commands $later -Name $name) { $fixed.Remove($name) } }
    $fixed
}

# Whether any of the commands could set the variable Name, as the guard reads them: a word that is the name or
# assigns it (NAME=, NAME+=, NAME[i]=), which read, mapfile, printf -v, unset, getopts, declare, export, for and an
# assignment all take it as; ${NAME:=…} or ${NAME=…}; arithmetic or code the guard can't see that names it; or any
# command that can set a variable whose name the guard can't read: eval, source, ., trap, a declare -n nameref, or
# read, mapfile, printf -v, declare and the like given a built word.
function Test-BashSetsName {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [object[]] $Commands, [Parameter(Mandatory)] [string] $Name)

    $writers = 'read', 'mapfile', 'readarray', 'declare', 'typeset', 'local', 'readonly', 'export', 'getopts', 'unset', 'let', 'printf', 'wait'
    $escaped = [regex]::Escape($Name)
    $named = "(?<![A-Za-z0-9_])$escaped(?![A-Za-z0-9_])"
    foreach ($resolved in $Commands) {
        $words = $resolved.Words
        if ($resolved.Runs -and $resolved.Runs -match $named) { return $true }
        $start = Get-BashInnerStart -Words $words
        $program = if ($start -lt $words.Count) { $words[$start] } else { '' }
        if ($program -cin 'eval', 'source', '.', 'trap') { return $true }
        $nameref = $program -cin 'declare', 'typeset', 'local' -and @($words | Where-Object { $_ -cmatch '\A-[A-Za-z]*n' }).Count
        # mapfile's -C runs a callback, code the guard doesn't read.
        $callback = $program -cin 'mapfile', 'readarray' -and @($words | Where-Object { $_ -cmatch '\A-[A-Za-z]*C' }).Count
        if ($nameref -or $callback -or ($program -cin $writers -and @($resolved.Built | Where-Object { $_ }).Count)) { return $true }
        # A writer may take the name joined to its option (printf -vr, read -ar, wait -pr): any word naming it counts.
        if ($program -cin $writers -and @($words | Select-Object -Skip ($start + 1) | Where-Object { $_ -cmatch $named -or $_ -cmatch "\A-[A-Za-z0-9]*$escaped\z" }).Count) { return $true }
        foreach ($word in $words) {
            if ($word -ceq $Name -or $word -cmatch "\A$escaped(?:\+?=|\[)" -or $word -cmatch "\$\{$escaped(?:\[[^\]]*\])?:?=") { return $true }
        }
    }
    $false
}

# Marks, beside each word of each command, whether it's a built word whose value can't be an option or a refspec,
# because it's one word whatever the value, after fixed text that doesn't start with "-": "repos/$r" or
# repos/o/r/$id where $id is a for loop's field. A word Bash could split (an unquoted variable, substitution or
# arithmetic) or that brace expansion makes several, or one whose first character is the value's, isn't. A for
# loop's variable is one field when its list holds no quoted expansion, no quoted white space and no unquoted glob,
# and no other command could set it (Test-BashSetsName). Nothing is inert in an input that names IFS, which sets how
# Bash splits.
function Set-BashInertWord {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Command, [Parameter(Mandatory)] [AllowEmptyCollection()] [Collections.Generic.List[object]] $Commands)

    $ifs = Test-BashNamesIfs -Command $Command
    $fields = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    # Each for loop's command, by its variable's name, and the names some loop gives a list that isn't plain fields. A
    # name whose every loop is over plain fields, and that no other command could set, holds one field.
    $loops = [Collections.Generic.Dictionary[string, Collections.Generic.HashSet[int]]]::new([StringComparer]::Ordinal)
    $unsafe = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    for ($k = 0; $k -lt $Commands.Count; $k++) {
        $resolved = $Commands[$k]
        if (-not $resolved.PSObject.Properties['Shapes']) { continue }
        $words = $resolved.Words
        $start = Get-BashInnerStart -Words $words
        if ($start + 2 -ge $words.Count -or $words[$start] -cne 'for' -or $words[$start + 2] -cne 'in' -or $words[$start + 1] -notmatch '\A[A-Za-z_][A-Za-z0-9_]*\z') { continue }
        $name = $words[$start + 1]
        if (-not $loops.ContainsKey($name)) { $loops[$name] = [Collections.Generic.HashSet[int]]::new() }
        [void] $loops[$name].Add($k)
        $list = @($resolved.Shapes | Select-Object -Skip ($start + 3))
        if (@($list | Where-Object { $_.QuotedRisk -or $_.Glob -or $_.Brace }).Count) { [void] $unsafe.Add($name) }
    }
    foreach ($entry in $loops.GetEnumerator()) {
        if ($unsafe.Contains($entry.Key)) { continue }
        $others = @(for ($k = 0; $k -lt $Commands.Count; $k++) { if (-not $entry.Value.Contains($k)) { $Commands[$k] } })
        if (-not (Test-BashSetsName -Commands $others -Name $entry.Key)) { [void] $fields.Add($entry.Key) }
    }
    foreach ($resolved in $Commands) {
        $inert = [bool[]]::new($resolved.Words.Count)
        if (-not $ifs -and $resolved.PSObject.Properties['Shapes']) {
            for ($i = 0; $i -lt $resolved.Words.Count; $i++) {
                $shape = $resolved.Shapes[$i]
                if (-not $resolved.Built[$i] -or $shape.Brace -or -not $shape.Lead -or $shape.Lead -eq '-') { continue }
                $split = @($shape.Expansions | Where-Object { $_ -notmatch '\A\$\{?(?<n>[A-Za-z_][A-Za-z0-9_]*)\}?\z' -or -not $fields.Contains($Matches['n']) })
                $inert[$i] = -not $split.Count
            }
        }
        $resolved | Add-Member -NotePropertyName Inert -NotePropertyValue $inert -Force
    }
}

# Reads commands up to the end of the text or, when Close is ')', up to the unquoted ')' that ends a $( ) or <( ).
function Read-BashList {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [AllowEmptyString()] [string] $Close)

    $builder = New-BashBuilder
    $text = $Reader.Text
    while ($Reader.Index -lt $text.Length) {
        $c = $text[$Reader.Index]
        $next = if ($Reader.Index + 1 -lt $text.Length) { $text[$Reader.Index + 1] } else { [char] 0 }
        if ($c -in ' ', "`t", "`r") { Add-BashWord -Reader $Reader -Builder $builder; $Reader.Index++ }
        elseif ($c -eq "`n") {
            Complete-BashCommand -Reader $Reader -Builder $builder
            $Reader.Index++
            Read-BashHeredocBody -Reader $Reader
        }
        elseif ($c -eq '#' -and -not $builder.InWord) {
            $end = $text.IndexOf("`n", $Reader.Index)
            $Reader.Index = if ($end -lt 0) { $text.Length } else { $end }
        }
        elseif ($c -eq '\') {
            if ($next -eq "`n") { $Reader.Index += 2; continue }
            if ($next -eq [char] 0) { Add-BashText -Builder $builder -Text '\'; $Reader.Index++; continue }
            Add-BashText -Builder $builder -Text $next -Quoted
            $Reader.Index += 2
        }
        elseif ($c -eq "'") { $Reader.Index++; Add-BashText -Builder $builder -Text (Read-BashSingleQuoted -Reader $Reader) -Quoted }
        elseif ($c -eq '"') { $Reader.Index++; Read-BashDoubleQuoted -Reader $Reader -Builder $builder }
        elseif ($c -eq '$') { Read-BashDollar -Reader $Reader -Builder $builder }
        elseif ($c -eq '`') { $Reader.Index++; Add-BashExpansion -Builder $builder -Text (Read-BashBackquote -Reader $Reader) -Computed }
        # A process substitution's value is the name of a pipe, which no option can be.
        elseif ($c -in '<', '>' -and $next -eq '(') { Add-BashExpansion -Builder $builder -Text (Read-BashSubstitution -Reader $Reader) }
        elseif ($c -in '<', '>') { Read-BashRedirect -Reader $Reader -Builder $builder }
        elseif ($c -eq '&' -and $next -eq '>') { Add-BashWord -Reader $Reader -Builder $builder; $Reader.Index++; Read-BashRedirect -Reader $Reader -Builder $builder }
        elseif ($builder.InPattern -and $c -in '|', '(', ')') {
            # In a case statement's pattern list, '|' separates patterns and ')' ends the list.
            Add-BashWord -Reader $Reader -Builder $builder
            if ($c -eq ')') { $builder.InPattern = $false }
            $Reader.Index++
        }
        elseif ($c -in '&', '|', ';') {
            Complete-BashCommand -Reader $Reader -Builder $builder
            $operator = foreach ($candidate in ';;&', '&&', '||', '|&', ';;', ';&', [string] $c) {
                if ($text.Substring($Reader.Index).StartsWith($candidate, [StringComparison]::Ordinal)) { $candidate; break }
            }
            $Reader.Index += $operator.Length
            # ";;", ";&" and ";;&" end a case item; the next pattern list follows.
            if ($operator -like ';[;&]*' -and $builder.CaseDepth -gt 0) { $builder.InPattern = $true }
        }
        elseif ($c -eq '(' -and $next -eq '(' -and -not $builder.InWord) {
            # An arithmetic command, (( … )) or for (( … )), read whole, as Bash reads it.
            $arithmetic = Read-BashArithmeticCommand -Reader $Reader
            Set-BashRuns -Builder $builder -Text $arithmetic -When (Test-BashNamesVariable -Text $arithmetic)
        }
        elseif ($c -eq '(') { Complete-BashCommand -Reader $Reader -Builder $builder; $builder.Depth++; $Reader.Index++ }
        elseif ($c -eq ')') {
            Complete-BashCommand -Reader $Reader -Builder $builder
            $Reader.Index++
            if ($builder.Depth -gt 0) { $builder.Depth-- }
            elseif ($Close -eq ')') { $Reader.ListAdded = $builder.Added; return }
            else { throw "Bash can't read it: a ')' at character $($Reader.Index) closes nothing." }
        }
        else { Add-BashText -Builder $builder -Text $c; $Reader.Index++ }
    }
    if ($Close) { throw "Bash can't read it: a `$( ), <( ) or >( ) isn't closed." }
    Complete-BashCommand -Reader $Reader -Builder $builder
    # Whether this list, not one nested in it, held a command: a substitution with none only redirects.
    $Reader.ListAdded = $builder.Added
}

# What one list of commands is reading: the current word (as Bash resolves it, with its expansions taken out, and its
# unquoted characters, where a quoted one is "\0"), the current command's words, and where a case statement stands.
function New-BashBuilder {
    [pscustomobject]@{
        Words = [Collections.Generic.List[string]]::new(); PlainWords = [Collections.Generic.List[string]]::new(); Built = [Collections.Generic.List[string]]::new()
       Word = [Text.StringBuilder]::new(); PlainWord = [Text.StringBuilder]::new(); Unquoted = [Text.StringBuilder]::new()
        InWord = $false; Quoted = $false; WordComputed = $null; Redirect = $null; Depth = 0; CaseDepth = 0; InPattern = $false; Added = $false; Runs = $null
        Inputs = [Collections.Generic.List[string]]::new()
        # The current word's shape (Set-BashInertWord): its first character when fixed text starts it ('' when an
        # expansion does), its unquoted expansions, and whether it holds a quoted expansion or quoted white space.
        Shapes = [Collections.Generic.List[object]]::new(); Lead = $null; Expansions = [Collections.Generic.List[string]]::new(); QuotedRisk = $false; Brace = $false
    }
}

function Add-BashText {
    param([Parameter(Mandatory)] [pscustomobject] $Builder, [Parameter(Mandatory)] [AllowEmptyString()] [string] $Text, [switch] $Quoted)

    [void] $Builder.Word.Append($Text)
    [void] $Builder.PlainWord.Append($Text)
    [void] $Builder.Unquoted.Append($(if ($Quoted) { "`0" } else { $Text }))
    $Builder.InWord = $true
    if ($Quoted) { $Builder.Quoted = $true }
    if ($null -eq $Builder.Lead -and $Text.Length) { $Builder.Lead = [string] $Text[0] }
    if ($Quoted -and $Text -match '\s') { $Builder.QuotedRisk = $true }
}

# An expansion in the current word, kept as written and left out of its plain form. -Computed marks a value Bash
# builds when it runs, which no rule can read. -InQuotes marks one inside double quotes, which Bash doesn't split,
# except "$@" and "${a[@]}", which give a word per element.
function Add-BashExpansion {
    param([Parameter(Mandatory)] [pscustomobject] $Builder, [Parameter(Mandatory)] [string] $Text, [switch] $Computed, [switch] $InQuotes)

    [void] $Builder.Word.Append($Text)
    [void] $Builder.Unquoted.Append("`0")
    $Builder.InWord = $true
    if ($Computed -and -not $Builder.WordComputed) { $Builder.WordComputed = $Text }
    if ($null -eq $Builder.Lead) { $Builder.Lead = '' }
    if ($InQuotes) { $Builder.QuotedRisk = $true }
    if (-not $InQuotes -or $Text -match '\A\$(?:@|\{[!#]?@|\{[^}]*\[@\])') { $Builder.Expansions.Add($Text) }
}

# A variable the input set to fixed text (Get-BashFixedVariable), added to the current word as that text when Bash
# would pass it as written: inside double quotes, or unquoted when it holds no white space or glob and isn't empty,
# since Bash would split, expand or drop it there. Returns whether it was added.
function Add-BashFixedValue {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder, [Parameter(Mandatory)] [string] $Name, [switch] $Quoted)

    if (-not $Reader.Fixed.ContainsKey($Name)) { return $false }
    $value = $Reader.Fixed[$Name]
    if (-not $Quoted -and ($value -eq '' -or $value -match '[\s*?\[]')) { return $false }
    # Quoted, so its text isn't read as a brace expression or a reserved word, which Bash doesn't do to a value.
    Add-BashText -Builder $Builder -Text $value -Quoted
    $true
}

# Ends the current word: a command's word, a redirection's target (dropped), or a heredoc's delimiter. An unquoted
# brace expression with a comma or "..", such as {x,-f} or {1..3}, makes the word one Bash builds when it runs.
function Add-BashWord {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder)

    if (-not $Builder.InWord) { return }
    $word = $Builder.Word.ToString()
    $Builder.Brace = $Builder.Unquoted.ToString() -match '\{[^{}\s]*(,|\.\.)[^{}\s]*\}'
    if (-not $Builder.WordComputed -and $Builder.Brace) { $Builder.WordComputed = $word }
    if ($Builder.Redirect -like 'heredoc*') {
        $Reader.Heredocs.Add([pscustomobject]@{ Delimiter = $word; Quoted = $Builder.Quoted; StripTabs = $Builder.Redirect -eq 'heredoc-strip' })
    }
    elseif ($Builder.Redirect -eq 'input') {
        # A file the command reads from its input (< file), which a Read deny rule may cover.
        $Builder.Inputs.Add($word)
    }
    elseif (-not $Builder.Redirect) {
        # An array element's assignment, a[i]=…, evaluates its index as arithmetic.
        Set-BashRuns -Builder $Builder -Text $word -When ($word -match '\A[A-Za-z_][A-Za-z0-9_]*\[[^\]]*[A-Za-z_][^\]]*\]\+?=')
        Add-BashCommandWord -Reader $Reader -Builder $Builder -Word $word -PlainWord $Builder.PlainWord.ToString()
    }
    $Builder.Redirect = $null
    foreach ($part in $Builder.Word, $Builder.PlainWord, $Builder.Unquoted) { [void] $part.Clear() }
    $Builder.InWord = $false
    $Builder.Quoted = $false
    $Builder.WordComputed = $null
    $Builder.Lead = $null
    $Builder.Expansions.Clear()
    $Builder.QuotedRisk = $false
    $Builder.Brace = $false
}

# Adds a word to the command being read, except where a case statement makes it something else: "case WORD in" ends
# a command of its own and starts the patterns, a pattern isn't a command's word, and "esac" ends the statement.
function Add-BashCommandWord {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder,
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Word, [Parameter(Mandatory)] [AllowEmptyString()] [string] $PlainWord
    )

    $keyword = -not $Builder.Quoted -and $Builder.Words.Count -eq 0
    if ($keyword -and $Word -ceq 'esac' -and $Builder.CaseDepth -gt 0) {
        $Builder.CaseDepth--
        $Builder.InPattern = $false
        return
    }
    if ($Builder.InPattern) { return }
    $Builder.Words.Add($Word)
    $Builder.PlainWords.Add($PlainWord)
   $Builder.Built.Add($Builder.WordComputed)
    $Builder.Shapes.Add([pscustomobject]@{
            Lead = $Builder.Lead; Expansions = $Builder.Expansions.ToArray(); QuotedRisk = $Builder.QuotedRisk; Brace = $Builder.Brace
            Glob = $Builder.Unquoted.ToString() -match '[*?[]'
        })
    if ($Builder.Words.Count -eq 3 -and $Builder.Words[0] -ceq 'case' -and $Word -ceq 'in' -and -not $Builder.Quoted) {
        Add-BashCommand -Reader $Reader -Builder $Builder
        $Builder.CaseDepth++
        $Builder.InPattern = $true
    }
}

function Complete-BashCommand {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder)

    Add-BashWord -Reader $Reader -Builder $Builder
    $Builder.Redirect = $null
    Add-BashCommand -Reader $Reader -Builder $Builder
}

# Moves the words read so far, if any, into a command of their own.
function Add-BashCommand {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder)

    if ($Builder.Words.Count) {
        $arithmetic = Get-BashArithmeticWord -Words $Builder.Words.ToArray()
        Set-BashRuns -Builder $Builder -Text "$arithmetic" -When ([bool] $arithmetic)
        $Reader.Commands.Add([pscustomobject]@{
                Words = $Builder.Words.ToArray(); PlainWords = $Builder.PlainWords.ToArray(); Native = $true
                Built = $Builder.Built.ToArray(); Runs = $Builder.Runs; Inputs = $Builder.Inputs.ToArray(); Shapes = $Builder.Shapes.ToArray()
            })
        $Builder.Inputs.Clear()
        $Builder.Added = $true
        $Builder.Runs = $null
        $Builder.Words.Clear()
        $Builder.PlainWords.Clear()
       $Builder.Built.Clear()
        $Builder.Shapes.Clear()
    }
    elseif ($Builder.Runs) {
        # Code with no word to carry it, such as a lone ((i)), is a command of its own.
        Add-BashRunsCommand -Commands $Reader.Commands -Text $Builder.Runs
        $Builder.Runs = $null
    }
}

# A redirection operator ("2>&1", ">>", "<<-"): a file descriptor's digits before it aren't a word, and the word after
# it is the redirection's target, or a heredoc's delimiter.
function Read-BashRedirect {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder)

    if ($Builder.InWord -and -not $Builder.Quoted -and $Builder.Word.ToString() -match '^\d+$') {
        [void] $Builder.Word.Clear()
        $Builder.InWord = $false
    }
    Add-BashWord -Reader $Reader -Builder $Builder
    $rest = $Reader.Text.Substring($Reader.Index)
    $operator = foreach ($candidate in '<<<', '<<-', '<<', '<>', '<&', '>>', '>&', '>|', '<', '>') {
        if ($rest.StartsWith($candidate, [StringComparison]::Ordinal)) { $candidate; break }
    }
    $Reader.Index += $operator.Length
    $Builder.Redirect = switch ($operator) { '<<' { 'heredoc' } '<<-' { 'heredoc-strip' } { $_ -in '<', '<>' } { 'input' } default { 'target' } }
}

function Read-BashSingleQuoted {
    param([Parameter(Mandatory)] [pscustomobject] $Reader)

    $end = $Reader.Text.IndexOf("'", $Reader.Index)
    if ($end -lt 0) { throw "Bash can't read it: a single quote isn't closed." }
    $value = $Reader.Text.Substring($Reader.Index, $end - $Reader.Index)
    $Reader.Index = $end + 1
    $value
}

# A double-quoted string, after its opening quote, added to the current word with its escapes resolved. A heredoc's
# body reads the same way, except that '"' is literal there and the body ends with the text.
function Read-BashDoubleQuoted {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder, [switch] $Heredoc)

    $text = $Reader.Text
    Add-BashText -Builder $Builder -Text '' -Quoted
    while ($Reader.Index -lt $text.Length) {
        $c = $text[$Reader.Index]
        $next = if ($Reader.Index + 1 -lt $text.Length) { $text[$Reader.Index + 1] } else { [char] 0 }
        if ($c -eq '"' -and -not $Heredoc) { $Reader.Index++; return }
        if ($c -eq '\' -and ($next -in '$', '`', '\' -or ($next -eq '"' -and -not $Heredoc))) { Add-BashText -Builder $Builder -Text $next -Quoted; $Reader.Index += 2 }
        elseif ($c -eq '\' -and $next -eq "`n") { $Reader.Index += 2 }
        elseif ($c -eq '$') { Read-BashDollar -Reader $Reader -Builder $Builder -Quoted }
        elseif ($c -eq '`') { $Reader.Index++; Add-BashExpansion -Builder $Builder -Text (Read-BashBackquote -Reader $Reader) -Computed -InQuotes }
        else { Add-BashText -Builder $Builder -Text $c -Quoted; $Reader.Index++ }
    }
    if (-not $Heredoc) { throw "Bash can't read it: a double quote isn't closed." }
}

# What a '$' starts, added to the current word: $'...' and $"..." quoting, resolved (inside double quotes or a heredoc,
# -Quoted, they're a literal '$'); a $( ) substitution, its commands read; and $((...)), ${...} and $name. All but
# the quoting are expansions. A substitution (except cat reading a quoted heredoc), $((...)) and ${...} with an
# operator are values Bash builds when it runs.
function Read-BashDollar {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder, [switch] $Quoted)

    $text = $Reader.Text
    $start = $Reader.Index
    $next = if ($start + 1 -lt $text.Length) { $text[$start + 1] } else { [char] 0 }
    if ($next -eq "'" -and -not $Quoted) { $Reader.Index += 2; Add-BashText -Builder $Builder -Text (Read-BashAnsiC -Reader $Reader) -Quoted; return }
    if ($next -eq '"' -and -not $Quoted) { $Reader.Index += 2; Read-BashDoubleQuoted -Reader $Reader -Builder $Builder; return }
    if (($next -eq '(' -and $start + 2 -lt $text.Length -and $text[$start + 2] -eq '(') -or $next -eq '[') {
        # $((…)), or the older $[…]: arithmetic, which reads a variable's value as an expression.
        $arithmetic = if ($next -eq '[') { Read-BashBracketed -Reader $Reader -Open '[' -Close ']' } else { Read-BashBracketed -Reader $Reader -Open '(' -Close ')' }
        Set-BashRuns -Builder $Builder -Text $arithmetic -When (Test-BashNamesVariable -Text $arithmetic.Substring(1))
        Add-BashExpansion -Builder $Builder -Text $arithmetic -Computed -InQuotes:$Quoted
        return
    }
    if ($next -eq '(') {
        $substitution = Read-BashSubstitution -Reader $Reader
        Add-BashExpansion -Builder $Builder -Text $substitution -Computed:(-not (Test-BashFixedSubstitution -Text $substitution)) -InQuotes:$Quoted
        return
    }
    if ($next -eq '{') {
        Assert-NoBashFunctionSubstitution -Text $text -At $start
        $expansion = Read-BashBracketed -Reader $Reader -Open '{' -Close '}'
        Set-BashRuns -Builder $Builder -Text $expansion -When (Test-BashExpansionRunsValue -Expansion $expansion)
        if ($expansion -match '\A\$\{(?<name>[A-Za-z_][A-Za-z0-9_]*)\}\z' -and (Add-BashFixedValue -Reader $Reader -Builder $Builder -Name $Matches['name'] -Quoted:$Quoted)) { return }
        Add-BashExpansion -Builder $Builder -Text $expansion -Computed -InQuotes:$Quoted
        return
    }
    $name = [regex]::Match($text.Substring($start + 1), '^(?:[A-Za-z_][A-Za-z0-9_]*|[0-9#?@*!$-])')
    if ($name.Success) {
        $Reader.Index += 1 + $name.Length
        if (Add-BashFixedValue -Reader $Reader -Builder $Builder -Name $name.Value -Quoted:$Quoted) { return }
        Add-BashExpansion -Builder $Builder -Text "`$$($name.Value)" -Computed -InQuotes:$Quoted
        return
    }
    $Reader.Index++
    Add-BashText -Builder $Builder -Text '$' -Quoted:$Quoted
}

# Whether a $( ) substitution's output is fixed text: cat reading a heredoc whose delimiter is quoted, so nothing in
# its body expands, and nothing after the heredoc but the closing ')'. This is how Claude Code writes a multi-line
# commit message. The body ends, as Bash ends it, at the first line that is the delimiter (with "<<-", after its
# leading tabs), so a second delimiter line can't hide a command after the first.
function Test-BashFixedSubstitution {
    param([Parameter(Mandatory)] [string] $Text)

    $header = [regex]::Match($Text, '\A\$\(\s*cat\s+<<(?<strip>-?)\s*(?:''(?<d>[^''\n]+)''|"(?<d>[^"\n]+)")[ \t]*\r?\n')
    if (-not $header.Success) { return $false }
    $lines = $Text.Substring($header.Length).Split("`n")
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i].TrimEnd("`r")
        if ($header.Groups['strip'].Value) { $line = $line.TrimStart("`t") }
        if ($line -ceq $header.Groups['d'].Value) {
            return (($lines | Select-Object -Skip ($i + 1)) -join "`n") -match '\A\s*\)\z'
        }
    }
    $false
}

# Throws when the '$' at At starts Bash 5.3's ${ cmd; } or ${| cmd; }, which runs commands in the current shell, as a
# substitution does (its manual, Command Substitution). The guard doesn't read their commands, so the input asks.
function Assert-NoBashFunctionSubstitution {
    param([Parameter(Mandatory)] [string] $Text, [Parameter(Mandatory)] [int] $At)

    if ($At + 2 -lt $Text.Length -and $Text[$At + 1] -eq '{' -and $Text[$At + 2] -in ' ', "`t", "`n", '|') {
        throw "Bash 5.3 runs the commands in `${ cmd; } or `${| cmd; }, which the guard doesn't read."
    }
}

# $((...)) or ${...}, kept as written: from the '$' to the bracket that closes the first one. Bash runs the $( ) and
# backquote substitutions inside it as it expands it (${X:-$(cmd)}), so their commands are read as commands of their own.
function Read-BashBracketed {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [char] $Open, [Parameter(Mandatory)] [char] $Close)

    $text = $Reader.Text
    $start = $Reader.Index
    $depth = 0
    for ($i = $start + 1; $i -lt $text.Length; $i++) {
        $substitution = $text[$i] -eq '$' -and $i + 1 -lt $text.Length -and $text[$i + 1] -eq '(' -and -not ($i + 2 -lt $text.Length -and $text[$i + 2] -eq '(')
        if ($text[$i] -eq '$') { Assert-NoBashFunctionSubstitution -Text $text -At $i }
        if ($substitution) { $Reader.Index = $i; [void] (Read-BashSubstitution -Reader $Reader); $i = $Reader.Index - 1 }
        elseif ($text[$i] -eq '`') { $Reader.Index = $i + 1; [void] (Read-BashBackquote -Reader $Reader); $i = $Reader.Index - 1 }
        elseif ($text[$i] -eq $Open) { $depth++ }
        elseif ($text[$i] -eq $Close -and --$depth -eq 0) {
            $Reader.Index = $i + 1
            return $text.Substring($start, $Reader.Index - $start)
        }
    }
    throw "Bash can't read it: a `$$Open isn't closed."
}

# $( ), <( ) or >( ): reads the commands inside as commands of their own and returns the substitution's text.
function Read-BashSubstitution {
    param([Parameter(Mandatory)] [pscustomobject] $Reader)

    $start = $Reader.Index
    $Reader.Index += 2
    Read-BashList -Reader $Reader -Close ')'
    $text = $Reader.Text.Substring($start, $Reader.Index - $start)
    Add-BashRedirectOnly -Commands $Reader.Commands -HeldCommand $Reader.ListAdded -Text $text
    $text
}

# A substitution that holds a redirection but no command, such as "$(<.env)", Bash's faster "$(cat .env)" (its
# manual, Command Substitution): it reads or writes a file with no subcommand for Claude Code's rules, or its Read
# deny rules on cat, to check. It's added as a command of its own that runs code, so the guard asks.
function Add-BashRedirectOnly {
    param(
        [Parameter(Mandatory)] [AllowEmptyCollection()] [Collections.Generic.List[object]] $Commands,
        [Parameter(Mandatory)] [bool] $HeldCommand, [Parameter(Mandatory)] [string] $Text
    )

    # HeldCommand is the substitution's own list's, so a command in the file's name ($(<"$(git rev-parse …)/.env"))
    # doesn't count.
    if ($HeldCommand -or $Text -notmatch '[<>]') { return }
    Add-BashRunsCommand -Commands $Commands -Text $Text
}

# Adds a command of its own that runs code the guard can't see, Text, so the guard asks for it.
function Add-BashRunsCommand {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [Collections.Generic.List[object]] $Commands, [Parameter(Mandatory)] [string] $Text)

    $Commands.Add([pscustomobject]@{ Words = @($Text); PlainWords = @($Text); Built = @(, $null); Native = $true; Runs = $Text })
}

# Marks the command being read as one that runs code the guard can't see, Text, When it holds (the first such text
# stays). Here that's Bash running a variable's value: arithmetic reads one as an expression, and an array index in
# it, a[$(cmd)], runs the substitution (Bash's manual, Shell Arithmetic), and ${x@P} expands one as a prompt string,
# which runs its substitutions; whatever set the value, the input, the environment or a read.
function Set-BashRuns {
    param([Parameter(Mandatory)] [pscustomobject] $Builder, [Parameter(Mandatory)] [AllowEmptyString()] [string] $Text, [Parameter(Mandatory)] [bool] $When)

    if ($When -and -not $Builder.Runs) { $Builder.Runs = $Text }
}

# Whether a ${…} expansion, or one nested in it, runs a variable's value (Bash's manual, Shell Parameter Expansion
# and Shell Arithmetic): ${x@P} expands it as a prompt string, which runs its substitutions; ${!x} expands the variable
# it names, index and all (not ${!a[@]} or ${!pre*}, which list keys or names); and arithmetic reads one, in an array
# index (${a[i]}) or a substring's offset or length (${s:i}, ${@:0:i}) that names a variable, or a $((…)) or $[…]
# inside. A pattern's bracket (${f//[^a-z]/_}) is no index.
function Test-BashExpansionRunsValue {
    param([Parameter(Mandatory)] [string] $Expansion)

    $name = '(?:[A-Za-z_]|\$[0-9@*])'
    $Expansion -cmatch '@P\}' -or $Expansion -match '\$\(\(|\$\[' -or
    $Expansion -match '\$\{!(?![A-Za-z_][A-Za-z0-9_]*(?:\[[@*]\]|[@*])\})' -or
    $Expansion -match "\`$\{#?[A-Za-z_][A-Za-z0-9_]*\[[^\]]*$name" -or
    $Expansion -match "\`$\{(?:[A-Za-z_][A-Za-z0-9_]*|[0-9@*])(?:\[[^\]]*\])?:(?![-=?+])[^}]*$name"
}

# Whether Bash arithmetic text names a variable, whose value it evaluates as an expression: a name, or a positional
# or special parameter that holds any text ($1, $@, $*, $-); not $#, $?, $$ or $!, which are always numbers, nor a
# number's own letters (0xff, 16#ff), unless a parameter comes right before it ($0x1 reads a name Bash builds).
function Test-BashNamesVariable {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Text)

    ($Text -replace '(?<![A-Za-z0-9_$])(?:0[xX][0-9A-Fa-f]+|[0-9]+#[0-9A-Za-z@_]+)', '') -match '[A-Za-z_]|\$[0-9@*-]'
}

# An arithmetic command, (( … )), from its first '(' to the ')' that closes it, which ends past it; throws when it
# isn't closed, since Bash won't run that either.
function Read-BashArithmeticCommand {
    param([Parameter(Mandatory)] [pscustomobject] $Reader)

    $text = $Reader.Text
    $start = $Reader.Index
    $depth = 0
    for ($i = $start; $i -lt $text.Length; $i++) {
        if ($text[$i] -eq '(') { $depth++ }
        elseif ($text[$i] -eq ')' -and --$depth -eq 0) {
            $Reader.Index = $i + 1
            return $text.Substring($start, $Reader.Index - $start)
        }
    }
    throw "Bash can't read it: a (( isn't closed."
}

# The text of a Bash command whose words evaluate a variable's value (Bash's manual, Shell Arithmetic and Bash
# Builtins), past the reserved words and wrappers Get-BashInnerStart skips: let; [[ with -eq, -ne, -lt, -le, -gt or
# -ge and an operand with a name in it; or declare, typeset, local or readonly with -i, or -n, whose nameref expands
# the variable it names, index and all; or $null.
function Get-BashArithmeticWord {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words)

    if (-not $Words.Count) { return $null }
    $inner = @($Words | Select-Object -Skip (Get-BashInnerStart -Words $Words))
    $comparison = '-eq', '-ne', '-lt', '-le', '-gt', '-ge'
    # The operands past a reserved word (if [[ …), but not a length, ${#a[@]}, which is always a number.
    $operands = @($inner | Where-Object { $_ -cnotin $comparison -and $_ -cnotin '[[', ']]', '!' -and $_ -notmatch '\A\$\{#[^}]*\}\z' })
    $arithmetic = ($inner.Count -and $inner[0] -ceq 'let') -or
        ($Words -ccontains '[[' -and @($Words | Where-Object { $_ -cin $comparison }).Count -and @($operands | Where-Object { Test-BashNamesVariable -Text $_ }).Count) -or
        ($inner.Count -and $inner[0] -cin 'declare', 'typeset', 'local', 'readonly' -and @($inner | Where-Object { $_ -cmatch '\A-[A-Za-z]*[in]' }).Count)
    if ($arithmetic) { $Words -join ' ' } else { $null }
}

# A backquoted substitution, after its opening backquote: inside it, '\' escapes only '`', '\' and '$'; its commands
# are read as commands of their own.
function Read-BashBackquote {
    param([Parameter(Mandatory)] [pscustomobject] $Reader)

    $text = $Reader.Text
    $inner = [Text.StringBuilder]::new()
    while ($true) {
        if ($Reader.Index -ge $text.Length) { throw "Bash can't read it: a backquote isn't closed." }
        $c = $text[$Reader.Index]
        $next = if ($Reader.Index + 1 -lt $text.Length) { $text[$Reader.Index + 1] } else { [char] 0 }
        if ($c -eq '`') { $Reader.Index++; break }
        if ($c -eq '\' -and $next -in '`', '\', '$') { [void] $inner.Append($next); $Reader.Index += 2 }
        else { [void] $inner.Append($c); $Reader.Index++ }
    }
    $sub = New-BashReader -Text $inner.ToString() -Commands $Reader.Commands -Fixed $Reader.Fixed
    Read-BashList -Reader $sub -Close ''
    $text = '`' + $inner.ToString() + '`'
    Add-BashRedirectOnly -Commands $Reader.Commands -HeldCommand $sub.ListAdded -Text $text
    $text
}

# A $'...' string, after its opening quote, with Bash's backslash escapes resolved.
function Read-BashAnsiC {
    param([Parameter(Mandatory)] [pscustomobject] $Reader)

    $text = $Reader.Text
    $value = [Text.StringBuilder]::new()
    while ($Reader.Index -lt $text.Length) {
        $c = $text[$Reader.Index]
        if ($c -eq "'") { $Reader.Index++; return $value.ToString() }
        if ($c -ne '\' -or $Reader.Index + 1 -ge $text.Length) { [void] $value.Append($c); $Reader.Index++; continue }
        $Reader.Index += 2
        [void] $value.Append((Read-BashAnsiCEscape -Reader $Reader -Letter $text[$Reader.Index - 1]))
    }
    throw "Bash can't read it: a `$'...' string isn't closed."
}

# The character a $'...' escape stands for, given the letter after its backslash; any digits it takes are read too.
function Read-BashAnsiCEscape {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [char] $Letter)

    $simple = [string] $Letter
    $named = 'abeEfnrtv'.IndexOf($Letter)
    if ($named -ge 0) { return "`a`b`e`e`f`n`r`t`v"[$named] }
    if ($simple -in '\', "'", '"', '?') { return $simple }
    # \nnn (octal, up to three digits, the letter being the first), \xHH, \uHHHH and \UHHHHHHHH.
    $number = switch -CaseSensitive -Regex ($simple) {
        '[0-7]' { $Reader.Index--; @{ Digits = '[0-7]{1,3}'; Base = 8 } }
        'x' { @{ Digits = '[0-9A-Fa-f]{1,2}'; Base = 16 } }
        'u' { @{ Digits = '[0-9A-Fa-f]{1,4}'; Base = 16 } }
        'U' { @{ Digits = '[0-9A-Fa-f]{1,8}'; Base = 16 } }
    }
    if ($number) {
        $run = [regex]::Match($Reader.Text.Substring($Reader.Index), "^$($number.Digits)")
        if ($run.Success) {
            $Reader.Index += $run.Length
            return [char]::ConvertFromUtf32([Convert]::ToInt32($run.Value, $number.Base))
        }
    }
    if ($Letter -ceq 'c' -and $Reader.Index -lt $Reader.Text.Length) {
        $Reader.Index++
        return [string] [char] ([int] [char]::ToUpperInvariant($Reader.Text[$Reader.Index - 1]) -bxor 64)
    }
    "\$Letter"
}

# The bodies of the heredocs started on the line just read, which follow it line by line up to each delimiter. An
# unquoted delimiter's body expands like a double-quoted string, so the commands in its $( ) are read too.
function Read-BashHeredocBody {
    param([Parameter(Mandatory)] [pscustomobject] $Reader)

    $text = $Reader.Text
    foreach ($heredoc in @($Reader.Heredocs)) {
        $body = [Text.StringBuilder]::new()
        while ($Reader.Index -lt $text.Length) {
            $end = $text.IndexOf("`n", $Reader.Index)
            $line = if ($end -lt 0) { $text.Substring($Reader.Index) } else { $text.Substring($Reader.Index, $end - $Reader.Index) }
            $Reader.Index = if ($end -lt 0) { $text.Length } else { $end + 1 }
            $compared = if ($heredoc.StripTabs) { $line.TrimStart("`t") } else { $line }
            if ($compared.TrimEnd("`r") -ceq $heredoc.Delimiter) { break }
            [void] $body.Append($line).Append("`n")
        }
        if (-not $heredoc.Quoted) {
            # The body is the command's input, not a word, so only the commands its substitutions run matter.
            $bodyReader = New-BashReader -Text $body.ToString() -Commands $Reader.Commands -Fixed $Reader.Fixed
            $bodyBuilder = New-BashBuilder
            Read-BashDoubleQuoted -Reader $bodyReader -Builder $bodyBuilder -Heredoc
            # Its @P or arithmetic on a variable runs too, as the body expands.
            if ($bodyBuilder.Runs) { Add-BashRunsCommand -Commands $Reader.Commands -Text $bodyBuilder.Runs }
        }
    }
    $Reader.Heredocs.Clear()
}

# Where a command's program is in its words: past PowerShell's "&" or "." invocation operator, or past what Claude
# Code's permissions page says it strips from a Bash command before matching a rule (Get-BashInnerStart).
function Get-InnerStart {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool)

    if ($Tool -eq 'Bash') { return Get-BashInnerStart -Words $Words }
    [int] ($Words.Count -and $Words[0] -cin '&', '.')
}

# The kit scripts that run words of their own arguments as a command: Invoke-WithPlaywrightImage.ps1 runs the words
# after its parameters on the host when no project uses Playwright.
$script:CommandRunnerScript = @('Invoke-WithPlaywrightImage.ps1')

# The commands a kit runner script (CommandRunnerScript) may run, when a resolved command's program is one, directly or
# through pwsh -File, by any spelling Get-PlainPathWord gives it (a short name, a glob, its case). Each word after the
# script that isn't an option could start it, since the script's switches and parameters, and a "--", may come in any
# order before it; each comes out as a command of its own, so the ask rules and the built-value check see it.
function Get-RunnerCommand {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [string] $WorkingDirectory
    )

    $words = $Resolved.Words
    $leaf = { param($word) $word.Replace('\', '/').Substring($word.Replace('\', '/').LastIndexOf('/') + 1) }
    $start = Get-InnerStart -Words $words -Tool $Tool
    if ($start -ge $words.Count) { return }
    # pwsh runs as its script the word after -File, or its first argument that isn't an option: any later word may be it.
    $places = if ((& $leaf $words[$start]) -match '^(?i:pwsh(\.exe)?)$') { @(($start + 1)..($words.Count - 1)) } else { @($start) }
    $isRunner = { param($word) @(Get-PlainPathWord -Words @('-', $word) -WorkingDirectory $WorkingDirectory | Select-Object -Skip 1 | Where-Object { (& $leaf $_) -in $script:CommandRunnerScript }).Count }
    $i = @($places | Where-Object { $_ -lt $words.Count -and (& $isRunner $words[$_]) } | Select-Object -First 1)
    if (-not $i.Count) { return }
    $i = $i[0]
    for ($j = $i + 1; $j -lt $words.Count; $j++) {
        if ($words[$j].StartsWith('-')) { continue }
        $command = [string[]] @($words[$j..($words.Count - 1)])
        [pscustomobject]@{
            Words      = $command
            PlainWords = $command
            # By index: a pipeline would drop the list's empty entries and shift the rest.
            Built      = @($Resolved.Built[$j..($words.Count - 1)])
            Inert      = if ($Resolved.PSObject.Properties['Inert']) { [bool[]] @($Resolved.Inert[$j..($words.Count - 1)]) } else { [bool[]]::new($command.Count) }
            Native     = -not (Test-PowerShellCommandName -Name $command[0])
        }
    }
}

# Where a Bash command's program is, past what Claude Code's permissions page says it strips before matching a rule:
# the wrappers timeout, time, nice, nohup, stdbuf, command (not "command -v", a lookup), builtin, noglob and bare xargs
# (not xargs with options), each with its own options; any leading NAME=value assignment, which an ask rule matches
# past; and a reserved word that opens a control-flow body or group ("then", "do", "{", "!"), whose body Claude Code
# checks too.
function Get-BashInnerStart {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words)

    $reserved = '!', '{', '}', 'if', 'then', 'else', 'elif', 'fi', 'do', 'done', 'while', 'until'
    # Each wrapper's options that take the next word as their value, and whether a bare operand (timeout's duration)
    # follows them.
    $wrappers = @{
        timeout = @{ Valued = '-s', '--signal', '-k', '--kill-after'; Operand = $true }
        time    = @{ Valued = @(); Operand = $false }
        nice    = @{ Valued = '-n', '--adjustment'; Operand = $false }
        nohup   = @{ Valued = @(); Operand = $false }
        stdbuf  = @{ Valued = '-i', '-o', '-e'; Operand = $false }
        command = @{ Valued = @(); Operand = $false }
        builtin = @{ Valued = @(); Operand = $false }
        noglob  = @{ Valued = @(); Operand = $false }
        xargs   = @{ Valued = @(); Operand = $false }
        # The guard's own addition (the GAP-051 follow-up): env runs the command after its options and assignments,
        # which the loop below skips. Its -S splits a string into a command, which the guard doesn't read (ADR-0077's
        # Known limits), so env -S is left as it is.
        env     = @{ Valued = '-u', '--unset', '-C', '--chdir', '-a', '--argv0', '-P'; Operand = $false }
    }
    $i = 0
    while ($i -lt $Words.Count) {
        $word = $Words[$i]
        $next = if ($i + 1 -lt $Words.Count) { $Words[$i + 1] } else { '' }
        if ($word -cin $reserved -or $word -match '^[A-Za-z_][A-Za-z0-9_]*\+?=') { $i++; continue }
        # env by its path too (/usr/bin/env), which runs the same program.
        if ($word.Replace('\', '/') -cmatch '/env\z') { $word = 'env' }
        if (-not $wrappers.ContainsKey($word) -or ($word -ceq 'command' -and $next -cin '-v', '-V') -or ($word -ceq 'xargs' -and $next.StartsWith('-'))) { break }
        $wrapper = $wrappers[$word]
        $at = $i
        $i++
        while ($i -lt $Words.Count -and $Words[$i].StartsWith('-') -and $Words[$i] -ne '-') {
            $option = $Words[$i]
            if ($word -ceq 'env' -and $option -cmatch '\A(?:-[^-]*S|--sp)') { return $at }
            # In a cluster of short options, as getopt reads one, the first that takes a value takes the rest of the word
            # (env -Cu: -C's value is u), or the next word when it's the last (env -iu X).
            $takes = $option -cin $wrapper.Valued
            if (-not $takes -and $option -cmatch '\A-[^-]{2,}\z') {
                $first = @(1..($option.Length - 1) | Where-Object { "-$($option[$_])" -cin $wrapper.Valued }) | Select-Object -First 1
                $takes = $null -ne $first -and $first -eq $option.Length - 1
            }
            $i += if ($takes) { 2 } else { 1 }
        }
        if ($wrapper.Operand) { $i++ }
    }
    $i
}

# The forms of one resolved command's words that the ask rules are matched against: as resolved, and past what Claude
# Code strips before matching, which is Bash's wrappers, assignments and reserved words, or PowerShell's "&" or "."
# (Get-InnerStart); and each of those with its paths and program name in their plain form (Get-PlainPathWord).
function Get-CommandWordForm {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [string] $WorkingDirectory
    )

    $bases = [Collections.Generic.List[string[]]]::new()
    $bases.Add($Resolved.Words)
    # With its expansions taken out too: an unset variable, or PowerShell's ${null}, is empty when it runs.
    if (($Resolved.PlainWords -join "`0") -cne ($Resolved.Words -join "`0")) { $bases.Add($Resolved.PlainWords) }
    foreach ($words in $bases) {
        $inner = @($words | Select-Object -Skip (Get-InnerStart -Words $words -Tool $Tool))
        $forms = @(, $words) + @(if ($inner.Count -and $inner.Count -ne $words.Count) { , [string[]] $inner })
        $forms = @($forms) + @(foreach ($form in $forms) { $without = Remove-RootOption -Words $form; if ($without) { , $without } })
        foreach ($form in $forms) {
            , $form
            # Each word's plain spelling, once: the program as Get-PlainPathWord names it, the rest as arguments.
            $plainOf = @(for ($i = 0; $i -lt $form.Count; $i++) {
                    $one = if ($i -eq 0) { @(Get-PlainPathWord -Words @($form[0]) -WorkingDirectory $WorkingDirectory) }
                    else { @(Get-PlainPathWord -Words @('-', $form[$i]) -WorkingDirectory $WorkingDirectory | Select-Object -Skip 1) }
                    , [string[]] $one
                })
            # A bracket glob that matches several files is also tried with each one alone in its place, as the shell
            # runs it where only that one matches: the guard reads a bracket more widely than Bash (ConvertFrom-BashGlob).
            # A '*' or '?' it reads nearly as the shell does, so its files stay together, in the order it sorts them.
            $tried = 0
            for ($i = 0; $i -lt $form.Count; $i++) {
                if (-not $form[$i].Contains('[') -or $plainOf[$i].Count -lt 2) { continue }
                # Each match tried alone costs more with each other file, and a hook that times out checks nothing, so
                # past 200 files across the command's bracket globs the guard asks instead.
                $tried += $plainOf[$i].Count
                if ($tried -gt 200) {
                    throw "its bracket globs (from $($form[$i])) match more than 200 files, more than it tries one by one."
                }
                foreach ($file in $plainOf[$i]) {
                    , [string[]] @(for ($j = 0; $j -lt $form.Count; $j++) { if ($j -eq $i) { $file } else { $plainOf[$j] } })
                }
            }
            $plain = [string[]] @($plainOf | ForEach-Object { $_ })
            if (($plain -join "`0") -cne ($form -join "`0")) { , $plain }
        }
    }
}

# A git or gh command's words without the options before its subcommand: git's global options (-C <path>,
# -c <name>=<value>, --git-dir, --no-pager), and gh's -R or --repo, which gh reads there as after the subcommand. Each
# option in ValuedGlobalOption takes the next word with it, unless joined ("-Ro/r", "--repo=o/r", "--git-dir=.git").
# So "gh -R o/r release delete v1" is also "gh release delete v1", which the rules that write "gh release" as one
# phrase meet, and "git -C x reset --hard" is "git reset --hard", which "git reset --hard *" meets. Nothing when the
# command isn't git's or gh's or has no such option.
function Remove-RootOption {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words)

    if (-not $Words.Count) { return }
    $leaf = $Words[0].Replace('\', '/')
    $program = ($leaf.Substring($leaf.LastIndexOf('/') + 1) -replace '(?i)\.exe\z', '').ToLowerInvariant()
    if (-not $script:ValuedGlobalOption.ContainsKey($program)) { return }
    $valued = $script:ValuedGlobalOption[$program]
    $i = 1
    while ($i -lt $Words.Count -and $Words[$i].StartsWith('-') -and $Words[$i] -ne '--') {
        $i += if ($Words[$i] -cin $valued) { 2 } else { 1 }
    }
    if ($i -eq 1 -or $i -ge $Words.Count) { return }
    , [string[]] @(@($Words[0]) + @($Words | Select-Object -Skip $i))
}

# A command's words with each path in one plain spelling, as the file system reads it: "\" as "/", and "/./" and "//"
# as "/" (./tools/./New-KitApp.ps1 runs ./tools/New-KitApp.ps1). A path with a glob in its last part is expanded
# against the working directory, as the shell expands it, and left as it is when nothing matches. A program named by
# its path or with ".exe" (C:\Git\cmd\git.exe, /usr/bin/git) is also named by its bare name, as the rules name it.
# In Bash too a "\" counts as "/": Bash passes it as written, a Windows program reads it as a folder separator in any
# name (Windows allows +, ( and $ in one), and a regex's "\" can't be told from a path's.
function Get-PlainPathWord {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [string] $WorkingDirectory)

    for ($i = 0; $i -lt $Words.Count; $i++) {
        $word = $Words[$i]
        if ($word -match '[/\\]') {
            $word = $word.Replace('\', '/')
            while ($word.Contains('/./')) { $word = $word.Replace('/./', '/') }
            $word = [regex]::Replace($word, '(?<=.)/{2,}', '/')
        }
        if ($word.Contains('/') -and $word.Contains('~') -and $WorkingDirectory) { $word = Expand-ShortPathName -Path $word -WorkingDirectory $WorkingDirectory }
        if ($word.Contains('/') -and $WorkingDirectory) {
            # Bash splits a glob only at '/', so there a '\' (quoted, in a bracket: [N\\]) is part of a name, not a folder.
            $globs = @($word) + @(if ($Words[$i].Contains('\') -and $Words[$i] -match '[*?[]') { [regex]::Replace($Words[$i].Replace('/./', '/'), '(?<=.)/{2,}', '/') })
            $expanded = @($globs | ForEach-Object { Expand-PathGlob -Path $_ -WorkingDirectory $WorkingDirectory } | Select-Object -Unique)
            if ($expanded.Count) { $expanded; continue }
        }
        if ($i -eq 0) {
            $leaf = [regex]::Match($word.Substring($word.LastIndexOf('/') + 1), '^(?<name>[^.]+)(?<exe>\.exe)?$', 'IgnoreCase')
            if ($leaf.Success -and ($leaf.Value -ne $word -or $leaf.Groups['exe'].Success)) { $leaf.Groups['name'].Value; continue }
        }
        $word
    }
}

# A path with each part that may be a Windows 8.3 short name (one with "~", such as NEW-KI~1.PS1) in its long form,
# where that file or folder exists: Path.GetFullPath expands a short name to the long one, as its docs say. Other
# parts keep their spelling, and on Linux and macOS, which have no short names, so does the whole path.
function Expand-ShortPathName {
    param([Parameter(Mandatory)] [string] $Path, [Parameter(Mandatory)] [string] $WorkingDirectory)

    $parts = $Path.Split('/')
    for ($i = 0; $i -lt $parts.Count; $i++) {
        if (-not $parts[$i].Contains('~')) { continue }
        try { $parts[$i] = Split-Path -Leaf ([IO.Path]::GetFullPath(($parts[0..$i] -join '/'), $WorkingDirectory)) }
        catch { continue }
    }
    $parts -join '/'
}

# The files a path with a glob (*, ? or [) in its last part names, relative to the working directory and spelled with
# the path's own folder, sorted; nothing when its last part has no glob or no file matches.
function Expand-PathGlob {
    param([Parameter(Mandatory)] [string] $Path, [Parameter(Mandatory)] [string] $WorkingDirectory)

    $folder = $Path.Substring(0, $Path.LastIndexOf('/') + 1)
    $leaf = $Path.Substring($folder.Length)
    if ($leaf -notmatch '[*?[]' -or $folder -match '[*?[]') { return }
    try {
        # Inside the try: Join-Path checks the path with the FileSystem provider, which throws for a folder name no
        # Windows path can hold (a regex's "|" or quote: "https://x/(a|b)/[^ ]*"). Such a folder holds no file to match.
        $directory = Join-Path $WorkingDirectory $folder
        # A file either shell would expand the glob to: PowerShell's wildcards or Bash's pattern matching, whose
        # bracket expressions also negate ([!x], [^x]) and name classes ([[:upper:]]), read as a superset by
        # ConvertFrom-BashGlob. Both ignore case here, as Windows opens a file whatever its case, so the guard tries
        # every file either could mean.
        $pattern = [Management.Automation.WildcardPattern]::new($leaf, [Management.Automation.WildcardOptions]::IgnoreCase)
        $bash = @(ConvertFrom-BashGlob -Glob $leaf)
        Get-ChildItem -LiteralPath $directory -Force -ErrorAction Stop |
            # A pattern PowerShell can't read matches nothing for PowerShell, and leaves Bash's readings to decide.
            Where-Object { $name = $_.Name; (& { try { $pattern.IsMatch($name) } catch { $false } }) -or @($bash | Where-Object { [regex]::IsMatch($name, $_, 'IgnoreCase, CultureInvariant') }).Count } |
            Sort-Object Name | ForEach-Object { $folder + $_.Name }
    }
    catch { return }
}

# Regexes that together match every name Bash could expand one path part to (pattern matching, Bash's manual
# 3.5.8.1), as a superset: '*' and '?' as Bash reads them, and each bracket expression as any one character, closed at
# any later ']' or left as a literal '['. Bash's own reading of a bracket (negation, classes, [=c=], [.c.], and a
# quoted ']' inside it, whose quotes are gone by now) is always one of these, so a glob can make the guard try more
# files, never fewer. Past 64 readings, one regex that matches any name.
function ConvertFrom-BashGlob {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Glob, [hashtable] $Read = [hashtable]::new([StringComparer]::Ordinal))

    # Each tail of the glob is read once (Read holds them), so many brackets cost no more than their readings.
    if ($Read.ContainsKey($Glob)) { return $Read[$Glob] }
    $prefix = ''
    for ($i = 0; $i -lt $Glob.Length; $i++) {
        $c = $Glob[$i]
        if ($c -ne '[') { $prefix += switch ($c) { '*' { '.*' } '?' { '.' } default { [regex]::Escape([string] $c) } }; continue }
        # Each later ']' could close this bracket, which then matches one character, or the '[' is literal; the rest
        # of the glob is read again from there.
        $tails = @(for ($k = $i + 1; $k -lt $Glob.Length; $k++) { if ($Glob[$k] -eq ']') { , @('.', ($k + 1)) } }) + , @('\[', ($i + 1))
        $readings = @(foreach ($tail in $tails) {
                foreach ($rest in ConvertFrom-BashGlob -Glob $Glob.Substring($tail[1]) -Read $Read) { "\A$prefix$($tail[0])$($rest.Substring(2, $rest.Length - 4))\z" }
            }) | Select-Object -Unique
        $Read[$Glob] = if (@($readings).Count -gt 64) { '\A.*\z' } else { $readings }
        return $Read[$Glob]
    }
    $Read[$Glob] = "\A$prefix\z"
    $Read[$Glob]
}

# The spellings of one resolved command that the ask rules are matched against: each of its word forms joined by
# spaces, and for a native command also with each cluster of short options split up ("-qf" as "-q -f"), as git's and
# gh's option parsers read it. Both are kept, so a rule written for the cluster ("-uf") still matches. A form with a
# word that holds white space is also spelled with that word in double quotes, as a rule may write it
# (pwsh -NoProfile -Command "Install-PSResource *), since any quoting of the word reaches the program as the same text.
function Get-CommandSpelling {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [string] $WorkingDirectory
    )

    foreach ($words in Get-CommandWordForm -Resolved $Resolved -Tool $Tool -WorkingDirectory $WorkingDirectory) {
        $words -join ' '
        if (@($words | Where-Object { $_ -match '\s' }).Count) {
            ($words | ForEach-Object { if ($_ -match '\s') { """$_""" } else { $_ } }) -join ' '
        }
        if ($Resolved.Native) {
            $split = foreach ($word in $words) {
                if ($word -cmatch '^-[A-Za-z][A-Za-z0-9]+$') { ($word.Substring(1).ToCharArray() | ForEach-Object { "-$_" }) -join ' ' } else { $word }
            }
            $split -join ' '
        }
    }
}

# Why the command guard asks before a command runs, or $null when it leaves the command to Claude Code's own rules.
# It resolves the command as the shell will and asks when an ask rule covers the result, so a spelling the rule's
# text misses ("git push --for'ce'") still prompts. It matches without regard to case, for both shells: Windows opens
# ./tools/new-kitapp.ps1 and runs GIT as readily as their usual spellings. WorkingDirectory is where a glob expands.
function Get-CommandGuardDecision {
    param(
        [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Command,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]] $AskRules,
        [string] $WorkingDirectory,
        # The Read deny rules, such as Read(./.env): a program that reads a file they cover asks.
        [AllowEmptyCollection()] [string[]] $ReadDenyRules = @(),
        # Where a Read rule's "/path" starts: the project whose settings hold it; the working directory when not given.
        [string] $ProjectDirectory
    )

    try { $commands = if ($Tool -eq 'Bash') { @(Get-BashCommand -Command $Command) } else { @(Get-PowerShellCommand -Command $Command) } }
    catch { return "The command guard (ADR-0077) can't resolve this command, so it asks: $($_.Exception.Message)" }
    $commands = @($commands | ForEach-Object { $_; Get-RunnerCommand -Resolved $_ -Tool $Tool -WorkingDirectory $WorkingDirectory })
    $asked = @(Get-AskedCommand -AskRules $AskRules -Tool $Tool)
    foreach ($resolved in $commands) {
        if ($resolved.PSObject.Properties['Runs'] -and $resolved.Runs) {
            return "The command guard (ADR-0077) asks because this command builds an argument when it runs, from code inside it that Claude Code's rules may not check: $($resolved.Runs)"
        }
        $built = @($resolved.Built | Where-Object { $_ })
        if ($built.Count -and (Test-AskedCommand -Resolved $resolved -Tool $Tool -Asked $asked -WorkingDirectory $WorkingDirectory)) {
            return "The command guard (ADR-0077) asks because this command, which an ask rule names, builds an argument when it runs, which no rule can read: $($built[0])"
        }
        try { $spellings = @(Get-CommandSpelling -Resolved $resolved -Tool $Tool -WorkingDirectory $WorkingDirectory) }
        catch { return "The command guard (ADR-0077) can't check this command, so it asks: $($_.Exception.Message)" }
        foreach ($spelling in $spellings | Select-Object -Unique) {
            foreach ($rule in $AskRules) {
                if (Test-PermissionRuleMatch -Rule $rule -Tool $Tool -Command $spelling -IgnoreCase) {
                    return "The command guard (ADR-0077) resolved this command to ""$spelling"", which the ask rule ""$rule"" covers."
                }
            }
        }
        $read = Get-DeniedRead -Resolved $resolved -Tool $Tool -ReadDenyRules $ReadDenyRules -WorkingDirectory $WorkingDirectory -ProjectDirectory $ProjectDirectory
        if ($read) { return "The command guard (ADR-0077) asks because this command names $read, and the program may read it itself." }
    }
    $null
}

# The rules in force for the project from one of its permission lists, ask or deny: .claude/settings.json's, and
# .claude/settings.local.json's when it exists (review mode adds its asks there, ADR-0035). Throws when either file can't be read, since the guard can't check anything
# without them.
function Get-ProjectRule {
    param([Parameter(Mandatory)] [string] $ProjectDir, [Parameter(Mandatory)] [ValidateSet('ask', 'deny')] [string] $List)

    foreach ($name in 'settings.json', 'settings.local.json') {
        $path = Join-Path $ProjectDir '.claude' $name
        if ($name -eq 'settings.local.json' -and -not (Test-Path -LiteralPath $path)) { continue }
        $settings = Get-Content -LiteralPath $path -Raw -ErrorAction Stop | ConvertFrom-Json -AsHashtable -ErrorAction Stop
        # Assigned, not taken from an if expression, which would unwrap a one-rule list into its string.
        $rules = $null
        if ($settings -is [Collections.IDictionary] -and $settings['permissions'] -is [Collections.IDictionary]) { $rules = $settings['permissions'][$List] }
        if ($null -eq $rules) { continue }
        if ($rules -isnot [Collections.IList] -or @($rules | Where-Object { $_ -isnot [string] }).Count) {
            throw "permissions.$List in .claude/$name isn't a list of rules."
        }
        $rules
    }
}

# A full path in the POSIX form Claude Code matches Read rules against on Windows (its permissions page: C:\Users\alice
# is /c/Users/alice), with "/" between its parts; elsewhere the path itself.
function ConvertTo-PosixPath {
    param([Parameter(Mandatory)] [string] $Path)

    $posix = $Path.Replace('\', '/')
    if ($posix -match '\A(?<drive>[A-Za-z]):(?<rest>.*)\z') { $posix = '/' + $Matches['drive'].ToLowerInvariant() + $Matches['rest'] }
    $posix.TrimEnd('/')
}

# A Read rule's path as a regex over a full path in POSIX form, ignoring case, with the literal folder it starts in.
# The syntax is Claude Code's permissions page's, "How path patterns match": "//path" from the file system's root,
# "~/path" from the home folder, "/path" from the settings source, the project, and "path" or "./path" from the
# working directory, where a one-part path matches at any depth (Read(.env) is Read(**/.env)), and so does a deny
# rule's one folder part (Read(secrets/**) matches a secrets folder at any depth). '*' matches within a part, '**'
# across parts, '?' one character, [...] one of a class ([!...] one outside it), and a path that matches a folder
# covers what is in it.
function ConvertFrom-ReadRule {
    param(
        [Parameter(Mandatory)] [string] $Rule, [Parameter(Mandatory)] [string] $WorkingDirectory, [Parameter(Mandatory)] [string] $HomeDirectory,
        [Parameter(Mandatory)] [string] $ProjectDirectory
    )

    if ($Rule -notmatch '\ARead\((?<path>.+)\)\z') { return }
    $path = $Matches['path']
    $outside = $true
    if ($path.StartsWith('//')) { $base = ''; $path = $path.Substring(1) }
    elseif ($path.StartsWith('~/')) { $base = ConvertTo-PosixPath -Path $HomeDirectory; $path = $path.Substring(1) }
    elseif ($path.StartsWith('/')) { $base = ConvertTo-PosixPath -Path $ProjectDirectory; $outside = $false }
    else {
        $base = ConvertTo-PosixPath -Path $WorkingDirectory
        $outside = $false
        if ($path.StartsWith('./')) { $path = $path.Substring(2) }
        # A path with one part (*.pem), or one folder part and a name (secrets/**, config/keys.json), matches at any
        # depth; a path that starts with a ** part (**/.env) already does.
        $path = if ($path.TrimEnd('/') -match '\A(?!\*\*(?:/|\z))[^/]+(?:/[^/]+)?\z') { "/**/$path" } else { "/$path" }
    }
    $regex = [Text.StringBuilder]::new('\A' + [regex]::Escape($base))
    for ($i = 0; $i -lt $path.Length; $i++) {
        $rest = $path.Substring($i)
        if ($rest.StartsWith('/**/')) { [void] $regex.Append('/(?:.*/)?'); $i += 3 }
        elseif ($rest -ceq '/**') { [void] $regex.Append('(?:/.*)?'); $i += 2 }
        elseif ($rest.StartsWith('**')) { [void] $regex.Append('.*'); $i++ }
        elseif ($path[$i] -eq '*') { [void] $regex.Append('[^/]*') }
        elseif ($path[$i] -eq '?') { [void] $regex.Append('[^/]') }
        elseif ($path[$i] -eq '[' -and $path.IndexOf(']', $i + 2) -gt $i) {
            $close = $path.IndexOf(']', $i + 2)
            $class = $path.Substring($i + 1, $close - $i - 1)
            $negate = $class.StartsWith('!')
            if ($negate) { $class = $class.Substring(1) }
            [void] $regex.Append('[' + $(if ($negate) { '^/' }) + ($class -replace '([\\\[\]^])', '\$1') + ']')
            $i = $close
        }
        else { [void] $regex.Append([regex]::Escape([string] $path[$i])) }
    }
    $firstGlob = $path.IndexOfAny([char[]] '*?[')
    $literal = $base + $(if ($firstGlob -lt 0) { $path } else { $path.Substring(0, $path.LastIndexOf('/', $firstGlob) + 1) })
    [pscustomobject]@{
        Rule    = $Rule
        Regex   = [regex]::new($regex.ToString() + '(?:/.*)?\z', 'IgnoreCase, CultureInvariant')
        # A folder named above this one, by a program that reads a whole tree, reads what the rule covers. Only for a
        # rule outside the project: every project folder is above Read(./.env).
        Literal = if ($outside) { $literal.TrimEnd('/') }
    }
}

# The programs that read every file under a folder they're given: archivers, copiers and recursive searches.
$script:TreeReader = @('tar', 'zip', '7z', 'Compress-Archive', 'cp', 'scp', 'rsync', 'Copy-Item', 'copy', 'robocopy', 'xcopy', 'grep', 'egrep', 'rg', 'findstr', 'Select-String', 'sls')

# The places in a command's words that hold no file for its program to read (review rounds 1 and 2): what Claude Code
# strips before the program, and the program itself unless it names a file (./.env runs it); every word of a command
# that only lists or tests names (ls, dir, stat, Get-ChildItem, Get-Item, Test-Path, git ls-files and git status);
# find's name, path and regex tests and its other values that aren't files; and a search's pattern: grep's, rg's and
# findstr's first operand unless an -e or -f gives the patterns, an -e value, and the value of an option that takes a
# number, a glob, a type or the like (each program's own options: rg's -T takes a type, grep's takes none); a file
# such as -f's, --ignore-file's or --exclude-from's is a file. Select-String's -Pattern or first operand; and git's
# --grep, -S and -G values.
function Get-NonFileOperand {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool)

    $skip = [Collections.Generic.HashSet[int]]::new()
    # Files joined to their option (grep -f.env, findstr /g:.env), which no word spells alone.
    $files = [Collections.Generic.List[string]]::new()
    $result = [pscustomobject]@{ Skip = $skip; Files = $files }
    $start = Get-InnerStart -Words $Words -Tool $Tool
    for ($i = 0; $i -lt $start -and $i -lt $Words.Count; $i++) { [void] $skip.Add($i) }
    if ($start -ge $Words.Count) { return $result }
    if ($Words[$start] -notmatch '[\\/]') { [void] $skip.Add($start) }
    $leaf = $Words[$start].Replace('\', '/')
    $program = [regex]::Replace($leaf.Substring($leaf.LastIndexOf('/') + 1), '(?i)\.exe\z', '').ToLowerInvariant()
    $rest = @(($start + 1)..($Words.Count - 1) | Where-Object { $_ -gt $start -and $_ -lt $Words.Count })
    $lists = $program -in 'ls', 'dir', 'stat', 'get-childitem', 'gci', 'get-item', 'gi', 'test-path'
    if ($program -eq 'git') {
        $sub = @(Get-SubcommandPlace -Words $Words -Start ($start + 1) | ForEach-Object { $Words[$_] })
        $lists = [bool] @($sub | Where-Object { $_ -cin 'ls-files', 'status' }).Count
    }
    if ($lists) { foreach ($k in $rest) { [void] $skip.Add($k) }; return $result }
    if ($program -eq 'find') {
        # Windows' find.exe is a text search, whose operands are files, so only these tests' values are skipped.
        $tests = '-name', '-iname', '-path', '-ipath', '-wholename', '-iwholename', '-regex', '-iregex', '-lname', '-ilname',
        '-type', '-xtype', '-maxdepth', '-mindepth', '-printf', '-size', '-perm', '-user', '-group', '-mtime', '-mmin',
        '-atime', '-amin', '-ctime', '-cmin', '-regextype'
        # With an action that reads what the tests match (-exec cat {} \;), a name or path test may name the file.
        $names = '-name', '-iname', '-path', '-ipath', '-wholename', '-iwholename', '-regex', '-iregex', '-lname', '-ilname'
        if (@($rest | Where-Object { $Words[$_] -cin '-exec', '-execdir', '-ok', '-okdir' }).Count) { $tests = @($tests | Where-Object { $_ -cnotin $names }) }
        for ($k = $start + 1; $k -lt $Words.Count - 1; $k++) { if ($Words[$k] -cin $tests) { [void] $skip.Add($k + 1); $k++ } }
    }
    elseif ($program -in 'grep', 'egrep', 'fgrep', 'rg') {
        $rg = $program -eq 'rg'
        # Each program's options that take a value (GNU grep's manual, rg --help); -e's is a pattern, -f's a file.
        $short = if ($rg) { 'efgtTmABCEjMrd' } else { 'efmABCdD' }
        # The short options whose value names files the program reads: a pattern file, or rg's -g glob of the files it
        # searches.
        $shortFiles = if ($rg) { 'fg' } else { 'f' }
        $long = if ($rg) {
            'regexp', 'file', 'glob', 'iglob', 'type', 'type-not', 'type-add', 'type-clear', 'max-count', 'after-context',
            'before-context', 'context', 'encoding', 'threads', 'max-columns', 'replace', 'max-depth', 'ignore-file', 'pre',
            'pre-glob', 'sort', 'sortr', 'color', 'colors', 'context-separator', 'field-match-separator',
            'field-context-separator', 'path-separator', 'max-filesize', 'dfa-size-limit', 'regex-size-limit', 'engine'
        }
        else { 'regexp', 'file', 'max-count', 'after-context', 'before-context', 'context', 'directories', 'devices', 'label', 'include', 'exclude', 'exclude-dir', 'exclude-from', 'binary-files' }
        # The long options whose value names files the program reads: a file of patterns or of names, a preprocessor,
        # or the files a search includes (grep's --include, rg's --glob): each program's own.
        $fileOptions = if ($rg) { 'file', 'ignore-file', 'pre', 'glob', 'iglob' } else { 'file', 'exclude-from', 'include' }
        # GNU grep's long options that take no value, so an exact one wins over a longer one it begins (--binary isn't
        # --binary-files), as getopt_long reads them.
        $booleans = if ($rg) { @() } else {
            'binary', 'text', 'ignore-case', 'no-ignore-case', 'invert-match', 'word-regexp', 'line-regexp', 'count',
            'color', 'colour', 'files-with-matches', 'files-without-match', 'only-matching', 'quiet', 'silent',
            'no-messages', 'byte-offset', 'line-number', 'with-filename', 'no-filename', 'initial-tab', 'null', 'null-data',
            'recursive', 'dereference-recursive', 'extended-regexp', 'fixed-strings', 'basic-regexp', 'perl-regexp',
            'line-buffered', 'version', 'help'
        }
        $explicit = $false
        $positional = $null
        $operands = $false
        for ($k = $start + 1; $k -lt $Words.Count; $k++) {
            $word = $Words[$k]
            if ($operands -or -not $word.StartsWith('-') -or $word -eq '-') { if ($null -eq $positional) { $positional = $k }; continue }
            if ($word -ceq '--') { $operands = $true; continue }
            if ($word.StartsWith('--')) {
                # A long option by its exact name or, for GNU grep, whose getopt_long takes one, a prefix of exactly one
                # option; a prefix of several that include a file option counts as that file option. rg takes no prefixes.
                $typed = $word.Substring(2).Split('=')[0]
                $valued = $word.Contains('=')
                $known = @(@($fileOptions) + @($long) + @($booleans) | Select-Object -Unique)
                $name = if ($typed -cin $known) { $typed }
                elseif (-not $rg -and $typed) {
                    $candidates = @($known | Where-Object { $_.StartsWith($typed, [StringComparison]::Ordinal) })
                    $file = @($candidates | Where-Object { $_ -cin $fileOptions })
                    if ($candidates.Count -eq 1) { $candidates[0] } elseif ($file.Count) { $file[0] }
                }
                if (-not $name -or $name -cin $booleans) { continue }
                if ($name -cin 'regexp', 'file') { $explicit = $true }
                if ($name -cin $fileOptions) { if (-not $valued) { $k++ } }
                elseif ($valued) { [void] $skip.Add($k) }
                else { [void] $skip.Add($k + 1); $k++ }
                continue
            }
            # A cluster of short options (-rn, -ie KEY, -A3): the first that takes a value takes the rest of the word,
            # or the next word.
            for ($c = 1; $c -lt $word.Length; $c++) {
                $letter = $word[$c]
                if (-not $short.Contains($letter)) { continue }
                $attached = $c + 1 -lt $word.Length
                if ($shortFiles.Contains($letter)) {
                    if ($letter -ceq 'f') { $explicit = $true }
                    if ($attached) { $files.Add($word.Substring($c + 1)) } else { $k++ }
                }
                else {
                    if ($letter -ceq 'e') { $explicit = $true }
                    if ($attached) { if ($letter -ceq 'e') { [void] $skip.Add($k) } } else { [void] $skip.Add($k + 1); $k++ }
                }
                break
            }
        }
        if (-not $explicit -and $null -ne $positional) { [void] $skip.Add($positional) }
    }
    elseif ($program -eq 'findstr') {
        # findstr's strings come first unless /c: or /g: gives them; its options start with "/", and /g: and /f: name a
        # file of strings or of files.
        foreach ($k in $rest) { if ($Words[$k] -match '\A/(?i:g|f):(?<file>.+)\z') { $files.Add($Matches['file']) } }
        $explicit = [bool] @($rest | Where-Object { $Words[$_] -match '\A/(?i:c|g):' }).Count
        $first = @($rest | Where-Object { -not $Words[$_].StartsWith('/') } | Select-Object -First 1)
        if (-not $explicit -and $first.Count) { [void] $skip.Add($first[0]) }
    }
    elseif ($program -in 'select-string', 'sls') {
        $switches = 'simplematch', 'casesensitive', 'quiet', 'list', 'notmatch', 'allmatches', 'noemphasis', 'raw'
        $pattern = $false
        for ($k = $start + 1; $k -lt $Words.Count; $k++) {
            $option = [regex]::Match($Words[$k], '\A-(?<name>[A-Za-z]+)(?<value>:.*)?\z', 'Singleline')
            if (-not $option.Success) { if (-not $pattern) { [void] $skip.Add($k); $pattern = $true }; continue }
            $name = $option.Groups['name'].Value.ToLowerInvariant()
            if (@($switches | Where-Object { $_.StartsWith($name, [StringComparison]::Ordinal) }).Count) { continue }
            if ($name.Length -ge 3 -and 'pattern'.StartsWith($name, [StringComparison]::Ordinal)) {
                $pattern = $true
                if ($option.Groups['value'].Success) { [void] $skip.Add($k) } else { [void] $skip.Add($k + 1); $k++ }
            }
            elseif (-not $option.Groups['value'].Success) { $k++ }
        }
    }
    elseif ($program -eq 'git') {
        for ($k = $start + 1; $k -lt $Words.Count; $k++) {
            if ($Words[$k] -cin '--grep', '-S', '-G') { [void] $skip.Add($k + 1); $k++ }
            elseif ($Words[$k] -cmatch '\A(?:--grep=|-S.|-G.)') { [void] $skip.Add($k) }
        }
    }
    $result
}

# The paths a resolved command may hand a program to read, as it may spell them: each word and each of its plain and
# expanded forms; the value in --opt=value, -Param:value, key=@file and @file; a Bash < redirection's target; on
# Windows, each part without the trailing dots and spaces or the ":stream" Windows ignores when it opens a file
# (.env::$DATA is .env); and a word built as the command runs with $HOME or $env:USERPROFILE as the home folder, and
# with the text after its last expansion as a path in the working directory ("$d/.env" may be ./.env). A message's
# value (-m, --title, --body, -Body) and a word with a line break in it are text, not paths.
function Get-ReadCandidate {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [string] $WorkingDirectory, [Parameter(Mandatory)] [string] $HomeDirectory
    )

    $message = '\A(?:-m|--message|--title|--body|--notes|--subject|-(?i:Body|Message|Title|Subject))\z'
    $gh = $Resolved.Words.Count -and $Resolved.Words[0] -match '(?:\A|[\\/])(?i:gh)(?:\.exe)?\z'
    $forms = @(Get-CommandWordForm -Resolved $Resolved -Tool $Tool -WorkingDirectory $WorkingDirectory)
    $words = foreach ($form in $forms) {
        $operands = Get-NonFileOperand -Words $form -Tool $Tool
        $operands.Files
        for ($i = 0; $i -lt $form.Count; $i++) {
            if ($operands.Skip.Contains($i)) { continue }
            if ($i -gt 0 -and ($form[$i - 1] -cmatch $message -or ($gh -and $form[$i - 1] -cin '-t', '-b'))) { continue }
            if ($form[$i] -match "`n" -or $form[$i] -cmatch '\A--?(?:message|title|body|notes|subject)[=:]') { continue }
            # A glob names the files it matches, which its expanded form (Get-CommandWordForm) holds; as written it's a
            # pattern (find -name, git's pathspecs), not a file.
            if ($form[$i] -match '[*?]') { continue }
            $form[$i]
        }
    }
    $inputs = if ($Resolved.PSObject.Properties['Inputs']) { $Resolved.Inputs } else { @() }
    $expansion = '\$(?:\{[^}]*\}|\([^)]*\)|(?i:env:)?[A-Za-z_][A-Za-z0-9_]*|[0-9#?@*!$-])'
    foreach ($word in @(@($words) + @($inputs)) | Select-Object -Unique) {
        $parts = [Collections.Generic.List[string]]::new()
        $parts.Add($word)
        if ($word -match '\A--?[^=\s]+=(?<v>.+)\z' -or $word -match '\A-[A-Za-z]+:(?<v>.+)\z' -or $word -match '=@(?<v>.+)\z' -or $word -match '\A-?[A-Za-z]?@(?<v>.+)\z') { $parts.Add($Matches['v']) }
        foreach ($part in @($parts)) {
            if ($part -notmatch $expansion) { continue }
            $parts.Add(([regex]::Replace($part, '\$\{?(?i:env:)?(?i:HOME|USERPROFILE)\}?', $HomeDirectory.Replace('$', '$$'))))
            $last = [regex]::Matches($part, $expansion) | Select-Object -Last 1
            $after = $part.Substring($last.Index + $last.Length).TrimStart('/', '\')
            if ($after) { $parts.Add($after) }
        }
        foreach ($part in $parts) {
            $part
            # Windows drops a part's trailing dots and spaces, and reads "name:stream" as the file name.
            $windows = (($part -split '[\\/]') | ForEach-Object -Begin { $first = $true } -Process {
                    $segment = $_
                    if (-not ($first -and $segment -match '\A[A-Za-z]:\z') -and $segment -notin '.', '..') {
                        if ($segment.Contains(':')) { $segment = $segment.Substring(0, $segment.IndexOf(':')) }
                        $segment = $segment.TrimEnd('.', ' ')
                    }
                    $first = $false
                    $segment
                }) -join '/'
            if ($windows -cne $part.Replace('\', '/')) { $windows }
        }
    }
}

# The Read deny rule a resolved command's file arguments meet, as "<path>, which <rule> covers", or nothing: a program
# that reads a file itself (gh's --body-file, curl's @file, git add then a push) can send what the rule keeps from
# Claude Code's own file tools.
function Get-DeniedRead {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [AllowEmptyCollection()] [string[]] $ReadDenyRules, [string] $WorkingDirectory, [string] $ProjectDirectory
    )

    if (-not $ReadDenyRules.Count) { return }
    $directory = if ($WorkingDirectory) { $WorkingDirectory } else { (Get-Location).Path }
    $project = if ($ProjectDirectory) { $ProjectDirectory } else { $directory }
    $homeDirectory = if ($HOME) { $HOME } else { [Environment]::GetFolderPath('UserProfile') }
    $rules = @($ReadDenyRules | ForEach-Object { ConvertFrom-ReadRule -Rule $_ -WorkingDirectory $directory -HomeDirectory $homeDirectory -ProjectDirectory $project })
    $start = Get-InnerStart -Words $Resolved.Words -Tool $Tool
    $program = if ($start -lt $Resolved.Words.Count) { $Resolved.Words[$start].Replace('\', '/') } else { '' }
    $program = [regex]::Replace($program.Substring($program.LastIndexOf('/') + 1), '(?i)\.exe\z', '')
    $tree = $program -in $script:TreeReader
    $below = @(if ($Resolved.PSObject.Properties['Below']) { $Resolved.Below })
    foreach ($candidate in @($below) + @(Get-ReadCandidate -Resolved $Resolved -Tool $Tool -WorkingDirectory $directory -HomeDirectory $homeDirectory)) {
        $path = if ($candidate -match '\A~(?=[\\/]|\z)') { $homeDirectory + $candidate.Substring(1) } else { $candidate }
        # A recursive lister's tree with its filter (Get-PowerShellListerTree: <folder>/**/<filter>, Below) meets a
        # rule when a name the filter matches can be one the rule's last part covers, anywhere below the folder: each
        # side's globs read as "x" or nothing, matched against the other.
        if ($candidate -in $below -and $path -match '\A(?<folder>.*)/\*\*/(?<filter>[^/]+)\z') {
            $folder = $Matches['folder']
            $filterText = $Matches['filter']
            $filter = [Management.Automation.WildcardPattern]::new($filterText, [Management.Automation.WildcardOptions]::IgnoreCase)
            $fromFilter = @(($filterText -replace '[*?]', 'x'), ($filterText -replace '[*?]', '')) | Where-Object { $_ }
            try { $folderFull = ConvertTo-PosixPath -Path ([IO.Path]::GetFullPath($folder, $directory)) } catch { continue }
            foreach ($rule in $rules) {
                $last = ($rule.Rule -replace '\A\w+\((.*)\)\z', '$1').Replace('\', '/').Split('/')[-1]
                # A rule outside the project whose folder is the listed one or below it (review round 6: Get-ChildItem
                # -Recurse ~ -Filter id_rsa meets ~/.ssh/**) meets any filter its last part can match; "**" matches all.
                if ($rule.Literal -and ($rule.Literal -ieq $folderFull -or $rule.Literal.StartsWith("$($folderFull.TrimEnd('/'))/", [StringComparison]::OrdinalIgnoreCase)) -and
                    ($last -eq '**' -or $filter.IsMatch(($last -replace '[*?]', 'x')) -or [Management.Automation.WildcardPattern]::new($last, [Management.Automation.WildcardOptions]::IgnoreCase).IsMatch(($filterText -replace '[*?]', 'x')))) {
                    return "$candidate, which the Read deny rule ""$($rule.Rule)"" covers"
                }
                $fromRule = @(($last -replace '[*?]', 'x'), ($last -replace '[*?]', '')) | Where-Object { $_ -and $filter.IsMatch($_) }
                foreach ($name in @($fromRule) + @($fromFilter)) {
                    foreach ($path in "$folder/$name", "$folder/x/$name") {
                        try { $full = ConvertTo-PosixPath -Path ([IO.Path]::GetFullPath($path, $directory)) } catch { continue }
                        if ($rule.Regex.IsMatch($full)) { return "$candidate, which the Read deny rule ""$($rule.Rule)"" covers" }
                    }
                }
            }
            continue
        }
        try { $full = ConvertTo-PosixPath -Path ([IO.Path]::GetFullPath($path, $directory)) } catch { continue }
        foreach ($rule in $rules) {
            if ($rule.Regex.IsMatch($full) -or ($tree -and $rule.Literal -and $rule.Literal.StartsWith("$full/", [StringComparison]::OrdinalIgnoreCase))) {
                return "$candidate, which the Read deny rule ""$($rule.Rule)"" covers"
            }
        }
    }
}

# The hook's answer for Claude Code: "ask" with the reason, as hookSpecificOutput (Claude Code's hooks page), in ASCII
# so the console's code page can't change it.
function ConvertTo-AskDecision {
    param([Parameter(Mandatory)] [string] $Reason)

    @{ hookSpecificOutput = [ordered]@{ hookEventName = 'PreToolUse'; permissionDecision = 'ask'; permissionDecisionReason = $Reason } } |
        ConvertTo-Json -Compress -EscapeHandling EscapeNonAscii
}

# Answers one PreToolUse hook call: the JSON to print, or $null to leave a Bash or PowerShell call to Claude Code's
# permission rules (and any other tool's call alone). ProjectDir is where .claude/ is; when it's empty, the input's
# cwd. Anything that goes wrong asks, so a failure never lets a command through unchecked.
function Invoke-CommandGuard {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $InputJson, [Parameter(Mandatory)] [AllowEmptyString()] [string] $ProjectDir)

    try {
        $hookInput = $InputJson | ConvertFrom-Json -AsHashtable -ErrorAction Stop
        $tool = if ($hookInput -is [Collections.IDictionary]) { $hookInput['tool_name'] }
        if ($tool -cnotin 'Bash', 'PowerShell') { return $null }
        $command = if ($hookInput['tool_input'] -is [Collections.IDictionary]) { $hookInput['tool_input']['command'] }
        if ($command -isnot [string]) { throw "the $tool call's tool_input.command isn't a string." }
        $cwd = [string] $hookInput['cwd']
        $directory = if ($ProjectDir) { $ProjectDir } else { $cwd }
        # A glob expands where the shell runs the command: the input's cwd, or the project when there's none.
        $workingDirectory = if ($cwd) { $cwd } else { $directory }
        $deny = @(Get-ProjectRule -ProjectDir $directory -List deny | Where-Object { $_.StartsWith('Read(', [StringComparison]::Ordinal) })
        $reason = Get-CommandGuardDecision -Tool $tool -Command $command -AskRules @(Get-ProjectRule -ProjectDir $directory -List ask) -ReadDenyRules $deny -WorkingDirectory $workingDirectory -ProjectDirectory $directory
    }
    catch {
        $reason = "The command guard (ADR-0077) failed, so it asks: $($_.Exception.Message)"
    }
    if ($reason) { ConvertTo-AskDecision -Reason $reason }
}

Export-ModuleMember -Function Test-PermissionRuleMatch, Get-CommandGuardDecision, Invoke-CommandGuard
