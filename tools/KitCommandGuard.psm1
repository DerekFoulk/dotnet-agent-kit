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
        [pscustomobject]@{
            Program    = if ($program.Success) { $program.Value } else { $parts[0] }
            Subcommand = if ($subcommand -and -not $subcommand.StartsWith('-')) { $subcommand }
        }
    }
}

# Whether a resolved command could be one the ask rules name (Get-AskedCommand): its program, by any of its spellings
# (Get-PlainPathWord, with a short name or a glob resolved in WorkingDirectory), matches an asked program, and the rule
# names no subcommand, or one of the command's words is that subcommand (a path by its last part: .../playwright.ps1),
# or the subcommand's place holds a word built when the command runs. That place is the first word after the program
# that isn't an option, read both ways: with every option taking no value (git --no-pager $p) and with each taking the
# next word (git -C . $p). A program that is itself built could be anything.
function Test-AskedCommand {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [AllowEmptyCollection()] [object[]] $Asked, [string] $WorkingDirectory
    )

    $words = $Resolved.Words
    $start = Get-InnerStart -Words $words -Tool $Tool
    if ($start -ge $words.Count) { return $false }
    if ($Resolved.Built[$start]) { return $true }
    $names = @($words[$start]) + @(Get-PlainPathWord -Words @($words[$start]) -WorkingDirectory $WorkingDirectory)
    $rest = @($words | Select-Object -Skip ($start + 1))
    $places = @(Get-SubcommandPlace -Words $words -Start ($start + 1))
    $builtSubcommand = [bool] @($places | Where-Object { $Resolved.Built[$_] }).Count
    foreach ($command in $Asked) {
        if (-not @($names | Where-Object { Test-WildcardMatch -Pattern $command.Program -Text $_ -IgnoreCase }).Count) { continue }
        if (-not $command.Subcommand -or $builtSubcommand) { return $true }
        $leaves = $rest | ForEach-Object { $_.Substring($_.Replace('\', '/').LastIndexOf('/') + 1) }
        if (@($leaves | Where-Object { [string]::Equals($_, $command.Subcommand, [StringComparison]::OrdinalIgnoreCase) }).Count) { return $true }
    }
    $false
}

# Where a command's subcommand may be, from Start: the first word that isn't an option, with every option taking no
# value, and again with each option that has no "=" taking the next word as its value.
function Get-SubcommandPlace {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [int] $Start)

    foreach ($valued in $false, $true) {
        $i = $Start
        while ($i -lt $Words.Count -and $Words[$i].StartsWith('-')) {
            $i += if ($valued -and -not $Words[$i].Contains('=') -and $i + 1 -lt $Words.Count -and -not $Words[$i + 1].StartsWith('-')) { 2 } else { 1 }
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
    $Element.Extent.Text
}

# Each command in a PowerShell command line, from PowerShell's own parser: Words holds the command as it will run
# ("&" or "." first when it's invoked with one), and Built, beside each word, the variable that makes it a value known
# only when the command runs (or $null). Runs names code that runs inside an argument: ( ), @( ), $( ) or { }, or a
# variable the input fills from a command's output. Throws when the text doesn't parse, since PowerShell won't run it
# either and nothing it holds can be resolved.
function Get-PowerShellCommand {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Command)

    $tokens = $null
    $errors = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput($Command, [ref] $tokens, [ref] $errors)
    if ($errors.Count) { throw "PowerShell can't parse it: $($errors[0].Message)" }

    $fromCommand = Get-PowerShellFilledVariable -Ast $ast
    # An environment variable whose name says it holds a secret, or the env: drive read by a name that may be one
    # (Get-ChildItem env:, Get-Content env:GH_TOKEN), is a command of its own that reads a secret.
    $secret = $ast.Find({ param($node) Test-PowerShellSecretRead -Node $node }, $true)
    if ($secret) { [pscustomobject]@{ Words = @($secret.Extent.Text); PlainWords = @($secret.Extent.Text); Built = @(, $null); Native = $false; Runs = $null; Secret = $secret.Extent.Text } }
    $isCommand = { param($node) $node -is [Management.Automation.Language.CommandAst] }
    # A variable that names a provider path, such as ${C:\repo\.env}, reads that item as the input runs, as Get-Content
    # would, and a method call ([IO.File]::ReadAllText(...)) can read a file or run a program as a command can,
    # wherever either sits: in an argument, in a pipeline's input, in an assignment a later argument uses, or alone, as
    # the output. Every command the input holds asks for it, and so does an input with no command.
    # So does a switch -File, which reads its file itself, and ForEach-Object given a method's name (% ReadToEnd).
    $readsItem = $ast.Find({ param($node) (Test-PowerShellProviderRead -Node $node) -or $node -is [Management.Automation.Language.InvokeMemberExpressionAst] -or (Test-PowerShellIndirectCall -Node $node) }, $true)
    $commandAsts = @($ast.FindAll($isCommand, $true))
    if ($readsItem -and -not $commandAsts.Count) {
        return [pscustomobject]@{ Words = @($readsItem.Extent.Text); PlainWords = @($readsItem.Extent.Text); Built = @(, $null); Native = $false; Runs = $readsItem.Extent.Text }
    }

    foreach ($commandAst in $commandAsts) {
        $words = [Collections.Generic.List[string]]::new()
        $built = [Collections.Generic.List[string]]::new()
        switch ($commandAst.InvocationOperator) {
            'Ampersand' { $words.Add('&'); $built.Add($null) }
            'Dot' { $words.Add('.'); $built.Add($null) }
        }
        $plainWords = [Collections.Generic.List[string]]::new($words)
        $dotWords = [Collections.Generic.List[string]]::new($words)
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
            $words.Add((ConvertTo-PowerShellWord -Element $element))
            $dotWords.Add((ConvertTo-PowerShellDotWord -Element $element))
            $plain = ConvertTo-PowerShellPlainWord -Element $element
            if ($null -ne $plain) { $plainWords.Add($plain) }
            # Any variable: the tool keeps none between calls, so its value comes from this input or the environment,
            # and either way is known only when the command runs. So is any other value that isn't written out as
            # text, such as a method call, an index or a list on a literal ('--forXe'.Replace('X','c')).
            $variable = $element.Find({ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] }, $true)
            # Assigned first: $( ) of an if that writes nothing would add an empty entry, not $null.
            $builtBy = if ($variable) { $variable.Extent.Text } elseif (-not (Test-PowerShellLiteral -Element $element)) { $element.Extent.Text } else { $null }
            $built.Add($builtBy)
        }
        $name = $words[$nameAt]
        $runs = $commandAst.Find({ param($node) $node.GetType() -in $script:ComputedArgumentAst }, $true)
        if (-not $runs) { $runs = $readsItem }
        if (-not $runs) {
            $runs = $commandAst.Find({ param($node) $node -is [Management.Automation.Language.VariableExpressionAst] -and ($fromCommand.Contains('*') -or $fromCommand.Contains((Get-PowerShellVariableName -Variable $node))) }, $true)
        }
        # Past --%, the words are as written.
        for ($i = $dotWords.Count; $i -lt $words.Count; $i++) { $dotWords.Add($words[$i]) }
        [pscustomobject]@{
            Words      = $words.ToArray()
            PlainWords = $plainWords.ToArray()
            DotWords   = $dotWords.ToArray()
            Built      = $built.ToArray()
            Native     = -not (Test-PowerShellCommandName -Name $name)
            Runs       = if ($runs) { $runs.Extent.Text } else { $null }
        }
    }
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
    $Element -is [Management.Automation.Language.ConstantExpressionAst]
}

# The variables a PowerShell input fills from a command's output: an assignment or a foreach over one, and $_ in a
# switch over one, which walks its output as foreach does; a common parameter such as -OutVariable that names the
# variable a command fills; and a pipeline's Tee-Object -Variable, or Set-Variable or New-Variable after a "|", where
# each name it's given counts (its value comes from the pipe). A method call needs none of these: it asks wherever it is.
function Get-PowerShellFilledVariable {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Ast)

    $filled = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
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
    # A redirection to the variable: drive (> variable:b) fills that variable with the command's output, and so can
    # any command that writes a path (Set-Content variable:b, Out-File -FilePath variable:/b, New-Item variable:b),
    # by any spelling of the drive's path: variable:\b, Variable::b, Microsoft.PowerShell.Core\Variable::b. A read
    # such as Get-Content variable:b counts too, since the guard doesn't tell a cmdlet's reads from its writes.
    $variablePath = '\A(?i:(?:Microsoft\.PowerShell\.Core\\)?Variable::|Variable:)[\\/]*(?<name>[^\\/]+)\z'
    $isPathArgument = {
        param($n)
        $n -is [Management.Automation.Language.StringConstantExpressionAst] -and
        ($n.Parent -is [Management.Automation.Language.FileRedirectionAst] -or $n.Parent -is [Management.Automation.Language.CommandAst] -or $n.Parent -is [Management.Automation.Language.CommandParameterAst])
    }
    foreach ($location in $Ast.FindAll($isPathArgument, $true)) {
        if ($location.Value -match $variablePath) { [void] $filled.Add($Matches['name']) }
        # The drive itself (Set-Location variable:, New-PSDrive -PSProvider Variable): any later path may be a variable,
        # so every variable counts as filled ("*").
        if ($location.Value -match '\A(?i:(?:Microsoft\.PowerShell\.Core\\)?Variable::?|Variable:)[\\/]*\z' -or
            ($location.Value -match '\A(?i:Variable)\z' -and $location.Parent -is [Management.Automation.Language.CommandParameterAst] -and $location.Parent.ParameterName -match '\A(?i:PSP)')) { [void] $filled.Add('*') }
    }
    foreach ($commandAst in $Ast.FindAll($isCommand, $true)) {
        $elements = @($commandAst.CommandElements)
        for ($i = 1; $i -lt $elements.Count - 1; $i++) {
            if ($elements[$i] -is [Management.Automation.Language.CommandParameterAst] -and $elements[$i].ParameterName -match '\A(?i:PSP)' -and
                $elements[$i + 1] -is [Management.Automation.Language.StringConstantExpressionAst] -and $elements[$i + 1].Value -match '\A(?i:Variable)\z') { [void] $filled.Add('*') }
        }
    }
    $match = [Management.Automation.Language.TokenKind[]] @('Imatch', 'Cmatch', 'Inotmatch', 'Cnotmatch')
    $fills = { param($node) $node -is [Management.Automation.Language.AssignmentStatementAst] -or $node -is [Management.Automation.Language.ForEachStatementAst] -or $node -is [Management.Automation.Language.SwitchStatementAst] -or ($node -is [Management.Automation.Language.BinaryExpressionAst] -and $node.Operator -in $match) }
    $fromFilled = { param($n) (& $isCommand $n) -or ($n -is [Management.Automation.Language.VariableExpressionAst] -and ($filled.Contains('*') -or $filled.Contains((Get-PowerShellVariableName -Variable $n)))) }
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
    # By its own name, its module's (Microsoft.PowerShell.Core\ForEach-Object) or an alias.
    if ($Node -isnot [Management.Automation.Language.CommandAst] -or $Node.GetCommandName() -notmatch '(?:\A|\\)(?i:ForEach-Object)\z|\A(?:%|foreach)\z') { return $false }
    $arguments = @($Node.CommandElements | Select-Object -Skip 1)
    [bool] @($arguments | Where-Object {
            ($_ -is [Management.Automation.Language.CommandParameterAst] -and $_.ParameterName.Length -ge 1 -and 'MemberName'.StartsWith($_.ParameterName, [StringComparison]::OrdinalIgnoreCase)) -or
            $_ -is [Management.Automation.Language.StringConstantExpressionAst] -or $_ -is [Management.Automation.Language.ExpandableStringExpressionAst] -or
            $_ -is [Management.Automation.Language.VariableExpressionAst]
        }).Count
}

# Whether a PowerShell node reads a secret from the environment: $env:NAME with a name Test-SecretName knows, or a
# command's argument naming the env: drive (env:, Env:\GH_T*, Environment::GH_TOKEN) by no name, a wildcard or such
# a name.
function Test-PowerShellSecretRead {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Node)

    if ($Node -is [Management.Automation.Language.VariableExpressionAst]) {
        return $Node.VariablePath.IsDriveQualified -and $Node.VariablePath.DriveName -eq 'env' -and (Test-SecretName -Name ($Node.VariablePath.UserPath -replace '\A(?i:env):', ''))
    }
    if ($Node -isnot [Management.Automation.Language.StringConstantExpressionAst] -or
        -not ($Node.Parent -is [Management.Automation.Language.CommandAst] -or $Node.Parent -is [Management.Automation.Language.CommandParameterAst])) { return $false }
    $path = [regex]::Match($Node.Value, '\A(?i:(?:Microsoft\.PowerShell\.Core\\)?Environment::|env:)[\\/]*(?<name>[^\\/]*)\z')
    $path.Success -and ($path.Groups['name'].Value -eq '' -or $path.Groups['name'].Value -match '[*?\[]' -or (Test-SecretName -Name $path.Groups['name'].Value))
}

# One argument of a PowerShell command with each variable in it as "..", the parent segment a built value may be
# (Get-Content "./$p/x"): a string's nested expressions, or an argument that is only a variable.
function ConvertTo-PowerShellDotWord {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    if ($Element -is [Management.Automation.Language.VariableExpressionAst]) { return '..' }
    if ($Element -is [Management.Automation.Language.ExpandableStringExpressionAst]) {
        $value = $Element.Value
        foreach ($nested in $Element.NestedExpressions) { $value = $value.Replace($nested.Extent.Text, '..') }
        return $value
    }
    ConvertTo-PowerShellWord -Element $Element
}

# A variable's name without its scope ($script:f is f); a drive-qualified one keeps its drive ($env:F).
function Get-PowerShellVariableName {
    param([Parameter(Mandatory)] [Management.Automation.Language.VariableExpressionAst] $Variable)

    $Variable.VariablePath.UserPath -replace '^(?i:global|local|script|private|using|variable):', ''
}

# One argument of a PowerShell command with its variables taken out, as if each were empty: a string's nested
# expressions removed ("--for${null}ce" is "--force"), and $null for an argument that is only a variable.
function ConvertTo-PowerShellPlainWord {
    param([Parameter(Mandatory)] [Management.Automation.Language.Ast] $Element)

    if ($Element -is [Management.Automation.Language.VariableExpressionAst]) { return $null }
    if ($Element -is [Management.Automation.Language.ExpandableStringExpressionAst]) {
        $value = $Element.Value
        foreach ($nested in $Element.NestedExpressions) { $value = $value.Replace($nested.Extent.Text, '') }
        return $value
    }
    ConvertTo-PowerShellWord -Element $Element
}

# The parts of a PowerShell command that compute a value when it runs: ( ), @( ), $( ) (in a string too) and { }.
# Any command can sit inside one, and Claude Code's docs don't say it checks commands there, so a wide allow such as
# "git commit *" would cover whatever they hold. A value built from expressions ('--for'+'ce') is no easier to read.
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
function Get-BashCommand {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Command)

    $reader = New-BashReader -Text $Command -Commands ([Collections.Generic.List[object]]::new())
    Read-BashList -Reader $reader -Close ''
    $reader.Commands
}

function New-BashReader {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Text, [Parameter(Mandatory)] [AllowEmptyCollection()] [Collections.Generic.List[object]] $Commands)

    [pscustomobject]@{ Text = $Text; Index = 0; Commands = $Commands; Heredocs = [Collections.Generic.List[object]]::new(); ListAdded = $false }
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
        elseif ($builder.InArray -and $c -in "`n", ')') {
            # A compound assignment's elements may span lines; its ')' ends it, not a subshell.
            Add-BashWord -Reader $Reader -Builder $builder
            if ($c -eq ')') { $builder.InArray = $false }
            $Reader.Index++
        }
        elseif ($c -eq '(' -and $builder.InWord -and -not $builder.InArray -and $builder.Word.ToString() -match '\A[A-Za-z_][A-Za-z0-9_]*(?:\[[^\]]*\])?\+?=\z') {
            # name=( … ): a compound assignment, whose words are elements (Bash's manual, Arrays), not a subshell.
            Add-BashWord -Reader $Reader -Builder $builder
            $builder.InArray = $true
            $Reader.Index++
        }
        elseif ($builder.InTest -and ($c -in '(', ')', '<', '>' -or ($c -in '&', '|' -and $next -eq $c))) {
            # Inside [[ … ]], &&, ||, ( ) group its expressions and < > compare strings (Bash's manual, Conditional
            # Constructs): they're words of the one command, not operators or redirections.
            Add-BashWord -Reader $Reader -Builder $builder
            $operator = if ($c -in '&', '|') { "$c$c" } else { [string] $c }
            Add-BashCommandWord -Reader $Reader -Builder $builder -Word $operator -PlainWord $operator
            $Reader.Index += $operator.Length
        }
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
        InTest = $false; InArray = $false; Inputs = [Collections.Generic.List[string]]::new()
        DotWord = [Text.StringBuilder]::new(); DotWords = [Collections.Generic.List[string]]::new()
    }
}

function Add-BashText {
    param([Parameter(Mandatory)] [pscustomobject] $Builder, [Parameter(Mandatory)] [AllowEmptyString()] [string] $Text, [switch] $Quoted)

    [void] $Builder.Word.Append($Text)
    [void] $Builder.PlainWord.Append($Text)
    [void] $Builder.DotWord.Append($Text)
    [void] $Builder.Unquoted.Append($(if ($Quoted) { "`0" } else { $Text }))
    $Builder.InWord = $true
    if ($Quoted) { $Builder.Quoted = $true }
}

# An expansion in the current word, kept as written and left out of its plain form. -Computed marks a value Bash
# builds when it runs, which no rule can read.
function Add-BashExpansion {
    param([Parameter(Mandatory)] [pscustomobject] $Builder, [Parameter(Mandatory)] [string] $Text, [switch] $Computed)

    [void] $Builder.Word.Append($Text)
    # As a parent segment, which a built value may be (cat ./${P:-..}/x).
    [void] $Builder.DotWord.Append('..')
    [void] $Builder.Unquoted.Append("`0")
    $Builder.InWord = $true
    if ($Computed -and -not $Builder.WordComputed) { $Builder.WordComputed = $Text }
}

# Ends the current word: a command's word, a redirection's target (dropped), or a heredoc's delimiter. An unquoted
# brace expression with a comma or "..", such as {x,-f} or {1..3}, makes the word one Bash builds when it runs.
function Add-BashWord {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder)

    if (-not $Builder.InWord) { return }
    $word = $Builder.Word.ToString()
    if (-not $Builder.WordComputed -and $Builder.Unquoted.ToString() -match '\{[^{}\s]*(,|\.\.)[^{}\s]*\}') { $Builder.WordComputed = $word }
    if ($Builder.Redirect -like 'heredoc*') {
        $Reader.Heredocs.Add([pscustomobject]@{ Delimiter = $word; Quoted = $Builder.Quoted; StripTabs = $Builder.Redirect -eq 'heredoc-strip' })
    }
    elseif ($Builder.Redirect -eq 'input') {
        # A file the command reads from its input (< file), which a Read deny rule may cover.
        $Builder.Inputs.Add($word)
    }
    elseif ($Builder.InArray -and -not $Builder.Redirect) {
        # A compound assignment's element, [i]=…, evaluates its index as arithmetic in an indexed array.
        $element = [regex]::Match($word, '\A\[(?<index>[^\]]*)\]\+?=')
        Set-BashRuns -Builder $Builder -Text $word -When ($element.Success -and (Test-BashNamesVariable -Text $element.Groups['index'].Value))
    }
    elseif (-not $Builder.Redirect) {
        # An array element's assignment, a[i]=…, evaluates its index as arithmetic.
        Set-BashRuns -Builder $Builder -Text $word -When ($word -match '\A[A-Za-z_][A-Za-z0-9_]*\[[^\]]*[A-Za-z_][^\]]*\]\+?=')
        Add-BashCommandWord -Reader $Reader -Builder $Builder -Word $word -PlainWord $Builder.PlainWord.ToString() -DotWord $Builder.DotWord.ToString()
    }
    $Builder.Redirect = $null
    foreach ($part in $Builder.Word, $Builder.PlainWord, $Builder.Unquoted, $Builder.DotWord) { [void] $part.Clear() }
    $Builder.InWord = $false
    $Builder.Quoted = $false
    $Builder.WordComputed = $null
}

# Adds a word to the command being read, except where a case statement makes it something else: "case WORD in" ends
# a command of its own and starts the patterns, a pattern isn't a command's word, and "esac" ends the statement.
function Add-BashCommandWord {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [pscustomobject] $Builder,
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Word, [Parameter(Mandatory)] [AllowEmptyString()] [string] $PlainWord,
        # The word with each expansion as "..", or the word itself.
        [AllowEmptyString()] [string] $DotWord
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
    $Builder.DotWords.Add($(if ($PSBoundParameters.ContainsKey('DotWord')) { $DotWord } else { $Word }))
   $Builder.Built.Add($Builder.WordComputed)
    # [[ opens a conditional command where its program would be, and ]] closes it.
    if (-not $Builder.Quoted -and $Word -ceq '[[' -and (Get-BashInnerStart -Words $Builder.Words.ToArray()) -eq $Builder.Words.Count - 1) { $Builder.InTest = $true }
    elseif ($Builder.InTest -and -not $Builder.Quoted -and $Word -ceq ']]') { $Builder.InTest = $false }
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
                Built = $Builder.Built.ToArray(); Runs = $Builder.Runs; Inputs = $Builder.Inputs.ToArray(); DotWords = $Builder.DotWords.ToArray()
            })
        $Builder.Inputs.Clear()
        $Builder.DotWords.Clear()
        $Builder.Added = $true
        $Builder.Runs = $null
        $Builder.InTest = $false
        $Builder.Words.Clear()
        $Builder.PlainWords.Clear()
       $Builder.Built.Clear()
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
        elseif ($c -eq '`') { $Reader.Index++; Add-BashExpansion -Builder $Builder -Text (Read-BashBackquote -Reader $Reader) -Computed }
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
        Add-BashExpansion -Builder $Builder -Text $arithmetic -Computed
        return
    }
    if ($next -eq '(') {
        $substitution = Read-BashSubstitution -Reader $Reader
        Add-BashExpansion -Builder $Builder -Text $substitution -Computed:(-not (Test-BashFixedSubstitution -Text $substitution))
        return
    }
    if ($next -eq '{') {
        Assert-NoBashFunctionSubstitution -Text $text -At $start
        $expansion = Read-BashBracketed -Reader $Reader -Open '{' -Close '}'
        Add-BashSecretRead -Reader $Reader -Text $expansion
        Set-BashRuns -Builder $Builder -Text $expansion -When (Test-BashExpansionRunsValue -Expansion $expansion)
        Add-BashExpansion -Builder $Builder -Text $expansion -Computed
        return
    }
    $name = [regex]::Match($text.Substring($start + 1), '^(?:[A-Za-z_][A-Za-z0-9_]*|[0-9#?@*!$-])')
    if ($name.Success) {
        $Reader.Index += 1 + $name.Length
        Add-BashSecretRead -Reader $Reader -Text "`$$($name.Value)"
        Add-BashExpansion -Builder $Builder -Text "`$$($name.Value)" -Computed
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

# Adds a command of its own that reads a secret, when an expansion, Text, or one nested in it, reads an environment
# variable whose name says it holds one (Test-SecretName), so the guard asks for it.
function Add-BashSecretRead {
    param([Parameter(Mandatory)] [pscustomobject] $Reader, [Parameter(Mandatory)] [string] $Text)

    foreach ($reference in [regex]::Matches($Text, '\$\{?[#!]?(?<name>[A-Za-z_][A-Za-z0-9_]*)')) {
        if (Test-SecretName -Name $reference.Groups['name'].Value) {
            $Reader.Commands.Add([pscustomobject]@{ Words = @($Text); PlainWords = @($Text); Built = @(, $null); Native = $true; Runs = $null; Secret = $Text })
            return
        }
    }
}

# Whether a variable's name says it holds a secret: TOKEN, SECRET, PASSWORD, PASSWD, CREDENTIAL, API_KEY, ACCESS_KEY,
# PRIVATE_KEY or CONNECTION_STRING in it, in any case (GH_TOKEN, DB_PASSWORD). A heuristic, for SEC-002: no rule says
# which variables hold secrets, and a name that hides one isn't caught.
function Test-SecretName {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Name)

    $Name -match '(?i)TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL|API_?KEY|ACCESS_?KEY|PRIVATE_?KEY|CONNECTION_?STRING'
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
    # Each comparison's two operands, the words beside it in [[ … ]], but not a length, ${#a[@]}, which is always a
    # number, nor the [[ ]] or ! around it.
    $operands = @(if ($Words -ccontains '[[') {
            for ($k = 1; $k -lt $Words.Count - 1; $k++) { if ($Words[$k] -cin $comparison) { $Words[$k - 1]; $Words[$k + 1] } }
        }) | Where-Object { $_ -cnotin '[[', ']]', '!', '(', ')' -and $_ -notmatch '\A\$\{#[^}]*\}\z' }
    $arithmetic = ($inner.Count -and $inner[0] -ceq 'let') -or
        @($operands | Where-Object { Test-BashNamesVariable -Text $_ }).Count -or
        ($inner.Count -and $inner[0] -cin 'declare', 'typeset', 'local', 'readonly' -and @($inner | Where-Object { $_ -cmatch '\A-[A-Za-z]*[in]' }).Count) -or
        @(Get-BashElementName -Words $inner | Where-Object { Test-BashNamesVariable -Text ([regex]::Match($_, '\[(?<index>[^\]]*)\]\z').Groups['index'].Value) }).Count
    if ($arithmetic) { $Words -join ' ' } else { $null }
}

# The words a Bash builtin takes as a variable's name, Words being the command past its reserved words and wrappers,
# that name an indexed element (a[i]), whose index Bash evaluates as arithmetic (Bash's manual, Arrays and Bash
# Builtins): any word of unset, read, declare and its kin, export, getopts, mapfile, readarray or wait; printf's -v
# value; and the word after -v or -R in test, [ or [[. An associative array's key isn't arithmetic, but the guard
# can't tell the two apart.
function Get-BashElementName {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words)

    if (-not $Words.Count) { return }
    $element = '\A[A-Za-z_][A-Za-z0-9_]*\[[^\]]*\]\z'
    $program = $Words[0]
    for ($k = 1; $k -lt $Words.Count; $k++) {
        $name = if ($program -cin 'unset', 'read', 'declare', 'typeset', 'local', 'readonly', 'export', 'getopts', 'mapfile', 'readarray', 'wait') { $Words[$k] }
        elseif ($program -ceq 'printf' -and $Words[$k] -cmatch '\A-v(?<name>.+)\z') { $Matches['name'] }
        elseif (($program -ceq 'printf' -and $Words[$k] -ceq '-v') -or ($program -cin 'test', '[', '[[' -and $Words[$k] -cin '-v', '-R')) {
            if ($k + 1 -lt $Words.Count) { $Words[$k + 1] }
        }
        if ($name -cmatch $element) { $name }
        $name = $null
    }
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
    $sub = New-BashReader -Text $inner.ToString() -Commands $Reader.Commands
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
            $bodyReader = New-BashReader -Text $body.ToString() -Commands $Reader.Commands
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
            Native     = -not (Test-PowerShellCommandName -Name $command[0])
        }
    }
}

# The string a resolved command runs as commands of its own (GAP-051), or nothing: a shell's -c or -Command string,
# what Invoke-Expression or eval runs, by its program's plain name (C:\Git\bin\bash.exe is bash). It comes back as the
# Shell that reads it (Bash or PowerShell) and its Text, for the guard to resolve as that shell would; or, where the
# guard can't read the string, with Asks saying why: a string built as the command runs, commands read from the
# input or a pipe (bash with no -c and no script, pwsh -Command -, a pipeline into Invoke-Expression), a script that
# is a process substitution, a -EncodedCommand that isn't base64, or cmd /c, whose own parser the guard lacks.
function Get-StringCommand {
    param([Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool)

    $words = $Resolved.Words
    $start = Get-InnerStart -Words $words -Tool $Tool
    if ($start -ge $words.Count) { return }
    $leaf = $words[$start].Replace('\', '/')
    $program = [regex]::Replace($leaf.Substring($leaf.LastIndexOf('/') + 1), '(?i)\.exe\z', '')
    $from = $start + 1
    # A shell's startup variables: BASH_ENV and ENV name a file a later shell runs, PROMPT_COMMAND, PS0 and PS4 hold
    # commands Bash runs (Bash's manual, Bash Variables).
    $startup = @($words | Where-Object { $_ -cmatch '\A(?:BASH_ENV|ENV|PROMPT_COMMAND|PS0|PS4)\+?=' })
    if ($Tool -eq 'Bash' -and $startup.Count) { return [pscustomobject]@{ Asks = "it sets $($startup[0].Split('=')[0]), which makes Bash run commands" } }
    $rest = @($words | Select-Object -Skip $from)
    $found = if ($program -match '\A(?i:bash|sh|dash|zsh|ksh|ash|mksh)\z') { Get-BashShellString -Words $words -From $from }
    elseif ($program -match '\A(?i:pwsh|pwsh-preview|powershell)\z') { Get-PwshString -Words $words -From $from -WindowsPowerShell:($program -match '\A(?i:powershell)\z') }
    elseif ($Tool -eq 'PowerShell' -and $program -match '\A(?i:Invoke-Expression|iex)\z') { Get-InvokeExpressionString -Words $words -From $from }
    elseif ($Tool -eq 'Bash' -and $program -ceq 'eval') {
        $first = if ($from -lt $words.Count -and $words[$from] -ceq '--') { $from + 1 } else { $from }
        if ($first -lt $words.Count) { [pscustomobject]@{ Shell = 'Bash'; Text = $words[$first..($words.Count - 1)] -join ' '; At = @($first..($words.Count - 1)) } }
    }
    elseif ($Tool -eq 'Bash' -and $program -cin 'source', '.') {
        if ($from -lt $words.Count -and (Test-StdinScript -Word $words[$from])) { [pscustomobject]@{ Asks = "$program runs the commands a pipe gives it" } }
    }
    elseif ($program -match '\A(?i:cmd)\z') {
        # With /c, /k or /r, or reading its input with none.
        [pscustomobject]@{ Asks = "cmd runs a command line, which the guard has no parser for" }
    }
    elseif ($program -match '\A(?i:wsl)\z') { Get-WslString -Words $words -From $from }
    elseif ($program -match '\A(?i:env)\z') {
        # env -S splits its string into a command (GNU env), much as a shell splits words.
        for ($i = $from; $i -lt $words.Count; $i++) {
            $split = [regex]::Match($words[$i], '\A(?:-S|--split-string)(?:=(?<v>.*))?\z|\A-S(?<v>.+)\z', 'Singleline')
            if (-not $split.Success) { continue }
            if ($split.Groups['v'].Success) { [pscustomobject]@{ Shell = 'Bash'; Text = $split.Groups['v'].Value; At = @($i) } }
            elseif ($i + 1 -lt $words.Count) { [pscustomobject]@{ Shell = 'Bash'; Text = $words[$i + 1]; At = @($i + 1) } }
            break
        }
    }
    elseif ($Tool -eq 'Bash' -and $program -ceq 'trap') {
        # trap's first operand is the command it runs on each signal after it, unless it's "-" (reset) (Bash Builtins).
        $first = @($rest | Where-Object { $_ -cnotin '-p', '-l', '-P', '--' } | Select-Object -First 1)
        $at = if ($first.Count) { [array]::IndexOf([string[]] $words, $first[0], $from) } else { -1 }
        if ($at -ge 0 -and $words[$at] -cne '-' -and $at + 1 -lt $words.Count) { [pscustomobject]@{ Shell = 'Bash'; Text = $words[$at]; At = @($at) } }
    }
    elseif ($Tool -eq 'Bash' -and (($program -cin 'complete', 'compgen', 'mapfile', 'readarray' -and $rest -ccontains '-C') -or ($program -ceq 'bind' -and $rest -ccontains '-x'))) {
        [pscustomobject]@{ Asks = "$program runs a command it's given as a string" }
    }
    elseif ($program -match '\A(?i:dotnet|msbuild)\z') {
        # MSBuild runs a PreBuildEvent or PostBuildEvent property as a command (its Exec task), and reads more
        # arguments, which the guard can't see, from an @ response file.
        $event = @($rest | Where-Object { $_ -match '\A(?i:(?:--?|/)(?:p|property))(?::|:.*[;,])\s*(?i:[A-Za-z_]*BuildEvent)\s*=' })
        if ($event.Count) { [pscustomobject]@{ Asks = "MSBuild runs a build event's command: $($event[0])" } }
        elseif (@($rest | Where-Object { $_.StartsWith('@') }).Count) { [pscustomobject]@{ Asks = "$program reads more arguments from a response file" } }
    }
    foreach ($string in @($found)) {
        if (-not $string.PSObject.Properties['At']) { $string; continue }
        $built = @($string.At | Where-Object { $Resolved.Built[$_] } | ForEach-Object { $Resolved.Built[$_] })
        if ($built.Count) { [pscustomobject]@{ Asks = "$program runs a string built as it runs: $($built[0])" } }
        else { [pscustomobject]@{ Shell = $string.Shell; Text = $string.Text; Program = $program } }
    }
}

# The string wsl runs in the distribution's default shell, from its first word that isn't an option (wsl --help):
# -d, -u, --cd and the other valued options take the next word, and -e, --exec or "--" end the options. With --exec
# no shell runs it, but reading it as a shell would asks for a superset.
function Get-WslString {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [int] $From)

    for ($i = $From; $i -lt $Words.Count; $i++) {
        if ($Words[$i] -in '-e', '--exec', '--') { $i++; break }
        if ($Words[$i] -in '-d', '--distribution', '-u', '--user', '--cd', '--distribution-id') { $i++; continue }
        if ($Words[$i].StartsWith('-')) { continue }
        break
    }
    if ($i -lt $Words.Count) { [pscustomobject]@{ Shell = 'Bash'; Text = $Words[$i..($Words.Count - 1)] -join ' '; At = @($i..($Words.Count - 1)) } }
}

# Whether a script operand reads its commands from a pipe: a process substitution, standard input, or "-".
function Test-StdinScript {
    param([Parameter(Mandatory)] [AllowEmptyString()] [string] $Word)

    $Word -match '\A[<>]\(' -or $Word -in '-', '/dev/stdin', '/dev/fd/0'
}

# The string a POSIX shell runs (bash's manual, Invoking Bash): with -c (in any cluster of options, -lc), its first
# operand. Without -c, the first operand is a script file, read by the shell itself; with none, or with -s, it reads
# its commands from its input, as it does from a process substitution. -o and -O take the next word, as do --rcfile
# and --init-file, and "--" ends the options.
function Get-BashShellString {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [int] $From)

    $command = $false
    $stdin = $false
    $info = $false
    $operand = $null
    for ($i = $From; $i -lt $Words.Count; $i++) {
        $word = $Words[$i]
        if ($word -ceq '--') { if ($i + 1 -lt $Words.Count) { $operand = $i + 1 }; break }
        if ($word -in '--version', '--help') { $info = $true; continue }
        if ($word -in '--rcfile', '--init-file') { $i++; continue }
        if ($word.StartsWith('--')) { continue }
        if ($word -cmatch '\A[-+][A-Za-z]+\z') {
            if ($word[0] -eq '-' -and $word.Contains('c')) { $command = $true }
            if ($word[0] -eq '-' -and $word.Contains('s')) { $stdin = $true }
            if ($word -cmatch '[oO]') { $i++ }
            continue
        }
        $operand = $i
        break
    }
    if ($command) {
        if ($null -ne $operand) { [pscustomobject]@{ Shell = 'Bash'; Text = $Words[$operand]; At = @($operand) } }
        return
    }
    if ($stdin -or ($null -eq $operand -and -not $info)) { return [pscustomobject]@{ Asks = 'the shell runs the commands its input gives it' } }
    if ($null -ne $operand -and (Test-StdinScript -Word $Words[$operand])) { [pscustomobject]@{ Asks = 'the shell runs the commands a pipe gives it' } }
}

# The string pwsh, or Windows PowerShell, runs (about_Pwsh, about_PowerShell_exe): -Command joins every later word
# into one string, -CommandWithArgs runs the next word with the rest as its arguments, -EncodedCommand runs the next
# word decoded from base64 UTF-16, -File runs a script, which PowerShell reads itself. A parameter may be shortened to
# any prefix pwsh reads as it (-c, -co, -e, -ec, -cwa), with "-", "--" or "/". The first word that isn't a parameter is
# a script for pwsh, and starts the command for Windows PowerShell, whose default is -Command. "-" as the command or
# script, or no command and no script, reads the commands from the input.
function Get-PwshString {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [int] $From, [switch] $WindowsPowerShell)

    $info = $false
    for ($i = $From; $i -lt $Words.Count; $i++) {
        $parameter = [regex]::Match($Words[$i], '\A(?:--?|[\u2013\u2014\u2015]|/)(?<key>[A-Za-z?]+)(?::(?<value>.*))?\z', 'Singleline')
        if (-not $parameter.Success) {
            if (Test-StdinScript -Word $Words[$i]) { return [pscustomobject]@{ Asks = 'PowerShell runs the commands its input gives it' } }
            if ($WindowsPowerShell) { return [pscustomobject]@{ Shell = 'PowerShell'; Text = $Words[$i..($Words.Count - 1)] -join ' '; At = @($i..($Words.Count - 1)) } }
            return
        }
        $attached = $parameter.Groups['value'].Success
        $valueAt = if ($attached) { $i } else { $i + 1 }
        $value = if ($attached) { $parameter.Groups['value'].Value } elseif ($valueAt -lt $Words.Count) { $Words[$valueAt] }
        switch (Get-PwshParameterKind -Key $parameter.Groups['key'].Value -WindowsPowerShell:$WindowsPowerShell) {
            'Command' {
                if ($null -eq $value) { return }
                if ($value -eq '-') { return [pscustomobject]@{ Asks = 'PowerShell runs the commands its input gives it' } }
                $rest = if ($valueAt + 1 -lt $Words.Count) { @($Words[($valueAt + 1)..($Words.Count - 1)]) } else { @() }
                return [pscustomobject]@{ Shell = 'PowerShell'; Text = (@($value) + $rest) -join ' '; At = @($i..($Words.Count - 1)) }
            }
            'CommandWithArgs' { if ($null -ne $value) { return [pscustomobject]@{ Shell = 'PowerShell'; Text = $value; At = @($valueAt) } }; return }
            'Encoded' {
                if ($null -eq $value) { return }
                try { $text = [Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($value)) }
                catch { return [pscustomobject]@{ Asks = "its -EncodedCommand isn't base64 the guard can decode" } }
                return [pscustomobject]@{ Shell = 'PowerShell'; Text = $text; At = @($valueAt) }
            }
            'File' { if ($null -ne $value -and (Test-StdinScript -Word $value)) { return [pscustomobject]@{ Asks = 'PowerShell runs the commands its input gives it' } }; return }
            'Value' { if (-not $attached) { $i++ } }
            'Info' { $info = $true }
            'Unknown' { return [pscustomobject]@{ Asks = "PowerShell's option $($Words[$i]) isn't one the guard knows" } }
        }
    }
    if (-not $info) { [pscustomobject]@{ Asks = 'PowerShell runs the commands its input gives it' } }
}

# What one of pwsh's command-line parameters is, by the shortest prefix pwsh reads as it (about_Pwsh): Command,
# CommandWithArgs, Encoded (-EncodedCommand), File, Value (one that takes the next word), Info (-Version, -Help),
# Switch, or Unknown, which asks: the guard can't tell whether it takes a value. Windows PowerShell's -Version takes a
# value.
function Get-PwshParameterKind {
    param([Parameter(Mandatory)] [string] $Key, [switch] $WindowsPowerShell)

    $k = $Key.ToLowerInvariant()
    $is = { param($full, $shortest) $full.StartsWith($k, [StringComparison]::Ordinal) -and $k.Length -ge $shortest }
    if ($k -eq 'cwa' -or (& $is 'commandwithargs' 8)) { return 'CommandWithArgs' }
    if ((& $is 'configurationname' 6) -or (& $is 'configurationfile' 6) -or (& $is 'custompipename' 2)) { return 'Value' }
    if (& $is 'command' 1) { return 'Command' }
    if ($k -in 'ex', 'ep' -or (& $is 'executionpolicy' 2) -or $k -eq 'ea' -or (& $is 'encodedarguments' 8)) { return 'Value' }
    if ($k -eq 'ec' -or (& $is 'encodedcommand' 1)) { return 'Encoded' }
    if (& $is 'file' 1) { return 'File' }
    if ($k -in 'if', 'of', 'wd' -or (& $is 'inputformat' 3) -or (& $is 'outputformat' 1) -or (& $is 'settingsfile' 8) -or
        (& $is 'windowstyle' 1) -or (& $is 'workingdirectory' 2) -or (& $is 'psconsolefile' 3)) { return 'Value' }
    if (& $is 'version' 1) { if ($WindowsPowerShell) { return 'Value' } else { return 'Info' } }
    if ($k -in '?', 'h' -or (& $is 'help' 1)) { return 'Info' }
    $switches = 'noprofile', 'nologo', 'noninteractive', 'noexit', 'login', 'interactive', 'mta', 'sta', 'noprofileloadtime',
    'servermode', 'namedpipeservermode', 'sshservermode', 'socketservermode', 'removeworkingdirectorytrailingcharacter'
    if (@($switches | Where-Object { $_.StartsWith($k, [StringComparison]::Ordinal) }).Count) { return 'Switch' }
    'Unknown'
}

# The strings Invoke-Expression runs: its -Command value or, without one, each word that isn't a parameter, since a
# common parameter's value could come first. With none, it runs what its pipeline gives it.
function Get-InvokeExpressionString {
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [AllowEmptyString()] [string[]] $Words, [Parameter(Mandatory)] [int] $From)

    $named = $null
    $candidates = [Collections.Generic.List[int]]::new()
    for ($i = $From; $i -lt $Words.Count; $i++) {
        $parameter = [regex]::Match($Words[$i], '\A-(?<key>[A-Za-z]+)(?<attached>:)?', 'Singleline')
        if (-not $parameter.Success) { $candidates.Add($i); continue }
        if (-not 'command'.StartsWith($parameter.Groups['key'].Value.ToLowerInvariant(), [StringComparison]::Ordinal)) { continue }
        $named = if ($parameter.Groups['attached'].Success) { $i } elseif ($i + 1 -lt $Words.Count) { $i + 1 }
        break
    }
    if ($null -ne $named) {
        $text = if ($named -eq $i) { $Words[$i].Substring($Words[$i].IndexOf(':') + 1) } else { $Words[$named] }
        return [pscustomobject]@{ Shell = 'PowerShell'; Text = $text; At = @($named) }
    }
    if (-not $candidates.Count) { return [pscustomobject]@{ Asks = 'Invoke-Expression runs what its pipeline gives it' } }
    foreach ($at in $candidates) { [pscustomobject]@{ Shell = 'PowerShell'; Text = $Words[$at]; At = @($at) } }
}

# The commands a program runs from the words after it (GAP-051): env, sudo, doas and exec run the command that follows
# their options and assignments, xargs with options runs its command (bare xargs is one of Claude Code's stripped
# wrappers), and find runs the words after each -exec, -execdir, -ok or -okdir up to ";" or "+". Each word after the
# program that isn't an option or an assignment could start the command, since an option's value may come first; each
# comes out as a command of its own, so the ask rules and every other check see it.
function Get-WrappedCommand {
    param([Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool)

    $words = $Resolved.Words
    $start = Get-InnerStart -Words $words -Tool $Tool
    if ($start -ge $words.Count) { return }
    $leaf = $words[$start].Replace('\', '/')
    $program = [regex]::Replace($leaf.Substring($leaf.LastIndexOf('/') + 1), '(?i)\.exe\z', '')
    $slices = @(if ($program -match '\A(?i:env|sudo|doas|exec|xargs)\z') {
        for ($j = $start + 1; $j -lt $words.Count; $j++) {
            if (-not $words[$j].StartsWith('-') -and $words[$j] -notmatch '\A[A-Za-z_][A-Za-z0-9_]*=') { , @($j, ($words.Count - 1)) }
        }
    }
    elseif ($program -match '\A(?i:find)\z') {
        for ($j = $start + 1; $j -lt $words.Count - 1; $j++) {
            if ($words[$j] -notin '-exec', '-execdir', '-ok', '-okdir') { continue }
            $end = $j + 1
            while ($end -lt $words.Count -and $words[$end] -notin ';', '+') { $end++ }
            if ($end -gt $j + 1) { , @(($j + 1), ($end - 1)) }
        }
    })
    foreach ($slice in $slices) {
        $range = $slice[0]..$slice[1]
        $command = [string[]] @($words[$range])
        # By index: a pipeline would drop the lists' empty entries and shift the rest.
        $object = [pscustomobject]@{
            Words      = $command
            PlainWords = [string[]] @($Resolved.PlainWords[$range])
            Built      = @($Resolved.Built[$range])
            Native     = -not (Test-PowerShellCommandName -Name $command[0])
        }
        if ($Resolved.PSObject.Properties['DotWords'] -and $Resolved.DotWords.Count -eq $words.Count) {
            $object | Add-Member -NotePropertyName DotWords -NotePropertyValue ([string[]] @($Resolved.DotWords[$range]))
        }
        $object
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
    }
    $i = 0
    while ($i -lt $Words.Count) {
        $word = $Words[$i]
        $next = if ($i + 1 -lt $Words.Count) { $Words[$i + 1] } else { '' }
        if ($word -cin $reserved -or $word -match '^[A-Za-z_][A-Za-z0-9_]*\+?=') { $i++; continue }
        if (-not $wrappers.ContainsKey($word) -or ($word -ceq 'command' -and $next -cin '-v', '-V') -or ($word -ceq 'xargs' -and $next.StartsWith('-'))) { break }
        $wrapper = $wrappers[$word]
        $i++
        while ($i -lt $Words.Count -and $Words[$i].StartsWith('-') -and $Words[$i] -ne '-') {
            $i += if ($Words[$i] -cin $wrapper.Valued) { 2 } else { 1 }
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
    # And with each expansion as "..", which a built value may be: cat ./${P:-..}/x meets */..*.
    if ($Resolved.PSObject.Properties['DotWords'] -and ($Resolved.DotWords -join "`0") -cne ($Resolved.Words -join "`0")) { $bases.Add($Resolved.DotWords) }
    foreach ($words in $bases) {
        $inner = @($words | Select-Object -Skip (Get-InnerStart -Words $words -Tool $Tool))
        $forms = @(, $words) + @(if ($inner.Count -and $inner.Count -ne $words.Count) { , [string[]] $inner })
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
    $directory = Join-Path $WorkingDirectory $folder
    try {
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
        # How many strings deep this command is: a command run from a string is checked as a command of its own.
        [int] $Depth = 0
    )

    try { $commands = if ($Tool -eq 'Bash') { @(Get-BashCommand -Command $Command) } else { @(Get-PowerShellCommand -Command $Command) } }
    catch { return "The command guard (ADR-0077) can't resolve this command, so it asks: $($_.Exception.Message)" }
    $commands = @($commands | ForEach-Object { $_; Get-RunnerCommand -Resolved $_ -Tool $Tool -WorkingDirectory $WorkingDirectory; Get-WrappedCommand -Resolved $_ -Tool $Tool })
    $asked = @(Get-AskedCommand -AskRules $AskRules -Tool $Tool)
    foreach ($resolved in $commands) {
        if ($resolved.PSObject.Properties['Runs'] -and $resolved.Runs) {
            return "The command guard (ADR-0077) asks because this command builds an argument when it runs, from code inside it that Claude Code's rules may not check: $($resolved.Runs)"
        }
        if ($resolved.PSObject.Properties['Secret'] -and $resolved.Secret) {
            return "The command guard (ADR-0077) asks because this command reads $($resolved.Secret) from the environment, whose name says it may hold a secret (SEC-002)."
        }
        $dump = Get-SecretDump -Resolved $resolved -Tool $Tool
        if ($dump) { return "The command guard (ADR-0077) asks because this command prints $dump, which may hold a secret (SEC-002)." }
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
        $read = Get-DeniedRead -Resolved $resolved -Tool $Tool -ReadDenyRules $ReadDenyRules -WorkingDirectory $WorkingDirectory
        if ($read) { return "The command guard (ADR-0077) asks because this command names $read, and the program may read it itself." }
        if (Test-GitAddForce -Resolved $resolved -Tool $Tool) {
            return 'The command guard (ADR-0077) asks because this command is git add --force, which adds files .gitignore keeps out, such as .env, for a later push to send.'
        }
        $fromString = Get-StringGuardDecision -Resolved $resolved -Tool $Tool -AskRules $AskRules -ReadDenyRules $ReadDenyRules -WorkingDirectory $WorkingDirectory -Depth $Depth
        if ($fromString) { return $fromString }
    }
    $null
}

# Why the guard asks for the string a resolved command runs as commands (Get-StringCommand), or $null: the string is
# checked as a command of its own, as its shell reads it, and asks where the guard can't read it, or past 4 strings
# deep. Each tool's ask rules mirror the other's, so a string is checked against its own shell's rules and, relabelled,
# the outer tool's.
function Get-StringGuardDecision {
    param(
        [Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]] $AskRules, [AllowEmptyCollection()] [string[]] $ReadDenyRules = @(),
        [string] $WorkingDirectory, [int] $Depth
    )

    foreach ($string in @(Get-StringCommand -Resolved $Resolved -Tool $Tool)) {
        if ($string.PSObject.Properties['Asks']) { return "The command guard (ADR-0077) asks because this command runs a string as commands, which it can't read: $($string.Asks)." }
        if ($Depth -ge 4) { return 'The command guard (ADR-0077) asks because this command runs a string that runs a string, more than 4 deep.' }
        $rules = @($AskRules) + @($AskRules | Where-Object { $_.StartsWith("$Tool(", [StringComparison]::Ordinal) } | ForEach-Object { "$($string.Shell)(" + $_.Substring($Tool.Length + 1) })
        $inner = Get-CommandGuardDecision -Tool $string.Shell -Command $string.Text -AskRules @($rules | Select-Object -Unique) -ReadDenyRules $ReadDenyRules -WorkingDirectory $WorkingDirectory -Depth ($Depth + 1)
        if ($inner) { return "$inner (It's in the string $($string.Program) runs.)" }
    }
    $null
}

# The ask and Read deny rules in force for one hook call, from every settings file Claude Code combines them from
# (its settings page: "Claude Code combines the permission rules from every settings level"), as far as they are
# files: the project's .claude/settings.json and settings.local.json in ProjectDir; the same two of the checkout the
# input's cwd is in, when that's another (a worktree, whose settings.local.json Set-AgentMode writes); the user's
# settings.json in UserSettingsDir; and managed-settings.json and managed-settings.d/*.json in ManagedSettingsDir
# (the managed settings page). Only the project's settings.json must exist. Throws when a file that exists can't be
# read, since the guard can't check anything without its rules.
function Get-GuardRule {
    param([Parameter(Mandatory)] [string] $ProjectDir, [string] $WorkingDirectory, [string] $UserSettingsDir, [string] $ManagedSettingsDir)

    $sources = [Collections.Generic.List[object]]::new()
    $sources.Add(@{ Path = Join-Path $ProjectDir '.claude' 'settings.json'; Root = $ProjectDir; Optional = $false })
    $sources.Add(@{ Path = Join-Path $ProjectDir '.claude' 'settings.local.json'; Root = $ProjectDir; Optional = $true })
    $checkout = if ($WorkingDirectory) { Find-CheckoutRoot -Directory $WorkingDirectory }
    if ($checkout -and -not [string]::Equals([IO.Path]::GetFullPath($checkout).TrimEnd('\', '/'), [IO.Path]::GetFullPath($ProjectDir).TrimEnd('\', '/'), [StringComparison]::OrdinalIgnoreCase)) {
        foreach ($name in 'settings.json', 'settings.local.json') { $sources.Add(@{ Path = Join-Path $checkout '.claude' $name; Root = $checkout; Optional = $true }) }
    }
    if ($UserSettingsDir) { $sources.Add(@{ Path = Join-Path $UserSettingsDir 'settings.json'; Root = $UserSettingsDir; Optional = $true }) }
    if ($ManagedSettingsDir) {
        $sources.Add(@{ Path = Join-Path $ManagedSettingsDir 'managed-settings.json'; Root = $ManagedSettingsDir; Optional = $true })
        $drop = Join-Path $ManagedSettingsDir 'managed-settings.d'
        if (Test-Path -LiteralPath $drop -PathType Container) {
            foreach ($file in Get-ChildItem -LiteralPath $drop -Filter '*.json' -File -ErrorAction Stop | Sort-Object Name) { $sources.Add(@{ Path = $file.FullName; Root = $ManagedSettingsDir; Optional = $true }) }
        }
    }
    $ask = [Collections.Generic.List[string]]::new()
    $deny = [Collections.Generic.List[string]]::new()
    foreach ($source in $sources) {
        if ($source.Optional -and -not (Test-Path -LiteralPath $source.Path -PathType Leaf)) { continue }
        foreach ($rule in Read-SettingsRule -Path $source.Path -Root $source.Root -List ask) { $ask.Add($rule) }
        foreach ($rule in Read-SettingsRule -Path $source.Path -Root $source.Root -List deny) { if ($rule.StartsWith('Read(', [StringComparison]::Ordinal)) { $deny.Add($rule) } }
    }
    [pscustomobject]@{ Ask = $ask.ToArray(); ReadDeny = $deny.ToArray() }
}

# The folder at or above Directory that holds a .git folder or file (a checkout or a worktree), or nothing.
function Find-CheckoutRoot {
    param([Parameter(Mandatory)] [string] $Directory)

    $current = [IO.DirectoryInfo]::new([IO.Path]::GetFullPath($Directory))
    while ($current) {
        if (Test-Path -LiteralPath (Join-Path $current.FullName '.git')) { return $current.FullName }
        $current = $current.Parent
    }
}

# The rules of one permission list, ask or deny, in one settings file. A Read rule anchored with one "/" is relative
# to the settings source (Claude Code's permissions page), the folder Root, so it comes back with that folder as its
# absolute "//" path. Throws when the file can't be read or the list isn't a list of rules.
function Read-SettingsRule {
    param([Parameter(Mandatory)] [string] $Path, [Parameter(Mandatory)] [string] $Root, [Parameter(Mandatory)] [ValidateSet('ask', 'deny')] [string] $List)

    $settings = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json -AsHashtable -ErrorAction Stop
    # Assigned, not taken from an if expression, which would unwrap a one-rule list into its string.
    $rules = $null
    if ($settings -is [Collections.IDictionary] -and $settings['permissions'] -is [Collections.IDictionary]) { $rules = $settings['permissions'][$List] }
    if ($null -eq $rules) { return }
    if ($rules -isnot [Collections.IList] -or @($rules | Where-Object { $_ -isnot [string] }).Count) {
        throw "permissions.$List in $Path isn't a list of rules."
    }
    foreach ($rule in $rules) {
        if ($rule -match '\ARead\(/(?!/)(?<path>.*)\)\z') { "Read(/$(ConvertTo-PosixPath -Path $Root)/$($Matches['path']))" } else { $rule }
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
# "~/path" from the home folder, "/path" from the settings source (Get-ProjectRule makes it absolute), and "path" or
# "./path" from the working directory, where a one-part path matches at any depth (Read(.env) is Read(**/.env)).
# '*' matches within a part, '**' across parts, '?' one character, and a path that matches a folder covers what is
# in it.
function ConvertFrom-ReadRule {
    param([Parameter(Mandatory)] [string] $Rule, [Parameter(Mandatory)] [string] $WorkingDirectory, [Parameter(Mandatory)] [string] $HomeDirectory)

    if ($Rule -notmatch '\ARead\((?<path>.+)\)\z') { return }
    $path = $Matches['path']
    $outside = $true
    if ($path.StartsWith('//')) { $base = ''; $path = $path.Substring(1) }
    elseif ($path.StartsWith('~/')) { $base = ConvertTo-PosixPath -Path $HomeDirectory; $path = $path.Substring(1) }
    elseif ($path.StartsWith('/')) { $base = ''; $outside = $false }
    else {
        $base = ConvertTo-PosixPath -Path $WorkingDirectory
        $outside = $false
        if ($path.StartsWith('./')) { $path = $path.Substring(2) }
        $path = if ($path.TrimEnd('/').Contains('/')) { "/$path" } else { "/**/$path" }
    }
    $regex = [Text.StringBuilder]::new('\A' + [regex]::Escape($base))
    for ($i = 0; $i -lt $path.Length; $i++) {
        $rest = $path.Substring($i)
        if ($rest.StartsWith('/**/')) { [void] $regex.Append('/(?:.*/)?'); $i += 3 }
        elseif ($rest -ceq '/**') { [void] $regex.Append('(?:/.*)?'); $i += 2 }
        elseif ($rest.StartsWith('**')) { [void] $regex.Append('.*'); $i++ }
        elseif ($path[$i] -eq '*') { [void] $regex.Append('[^/]*') }
        elseif ($path[$i] -eq '?') { [void] $regex.Append('[^/]') }
        else { [void] $regex.Append([regex]::Escape([string] $path[$i])) }
    }
    $firstGlob = $path.IndexOfAny([char[]] '*?')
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
        for ($i = 0; $i -lt $form.Count; $i++) {
            if ($i -gt 0 -and ($form[$i - 1] -cmatch $message -or ($gh -and $form[$i - 1] -cin '-t', '-b'))) { continue }
            if ($form[$i] -match "`n" -or $form[$i] -cmatch '\A--?(?:message|title|body|notes|subject)[=:]') { continue }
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
        [AllowEmptyCollection()] [string[]] $ReadDenyRules, [string] $WorkingDirectory
    )

    if (-not $ReadDenyRules.Count) { return }
    $directory = if ($WorkingDirectory) { $WorkingDirectory } else { (Get-Location).Path }
    $homeDirectory = if ($HOME) { $HOME } else { [Environment]::GetFolderPath('UserProfile') }
    $rules = @($ReadDenyRules | ForEach-Object { ConvertFrom-ReadRule -Rule $_ -WorkingDirectory $directory -HomeDirectory $homeDirectory })
    $start = Get-InnerStart -Words $Resolved.Words -Tool $Tool
    $program = if ($start -lt $Resolved.Words.Count) { $Resolved.Words[$start].Replace('\', '/') } else { '' }
    $program = [regex]::Replace($program.Substring($program.LastIndexOf('/') + 1), '(?i)\.exe\z', '')
    $tree = $program -in $script:TreeReader
    foreach ($candidate in Get-ReadCandidate -Resolved $Resolved -Tool $Tool -WorkingDirectory $directory -HomeDirectory $homeDirectory) {
        $path = if ($candidate -match '\A~(?=[\\/]|\z)') { $homeDirectory + $candidate.Substring(1) } else { $candidate }
        try { $full = ConvertTo-PosixPath -Path ([IO.Path]::GetFullPath($path, $directory)) } catch { continue }
        foreach ($rule in $rules) {
            if ($rule.Regex.IsMatch($full) -or ($tree -and $rule.Literal -and $rule.Literal.StartsWith("$full/", [StringComparison]::OrdinalIgnoreCase))) {
                return "$candidate, which the Read deny rule ""$($rule.Rule)"" covers"
            }
        }
    }
}

# What a resolved command prints that may hold secrets, or nothing: the environment (printenv; env, set, export or
# declare with nothing to run or name), or a stored credential (gh auth token, gh auth status --show-token or -t,
# git credential and its helpers, dotnet user-secrets list, az account get-access-token).
function Get-SecretDump {
    param([Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool)

    $words = $Resolved.Words
    $start = Get-InnerStart -Words $words -Tool $Tool
    if ($start -ge $words.Count) { return }
    $leaf = $words[$start].Replace('\', '/')
    $program = [regex]::Replace($leaf.Substring($leaf.LastIndexOf('/') + 1), '(?i)\.exe\z', '')
    $rest = @($words | Select-Object -Skip ($start + 1))
    if ($program -match '\A(?i:printenv)\z') { return 'the environment' }
    if ($program -match '\A(?i:env)\z') {
        $command = $false
        for ($i = 0; $i -lt $rest.Count; $i++) {
            if ($rest[$i] -cin '-u', '--unset', '-C', '--chdir') { $i++; continue }
            if ($rest[$i].StartsWith('-') -or $rest[$i] -match '\A[A-Za-z_][A-Za-z0-9_]*=') { continue }
            $command = $true
            break
        }
        if (-not $command) { return 'the environment' }
    }
    $onlyOptions = -not @($rest | Where-Object { -not $_.StartsWith('-') }).Count
    if ($Tool -eq 'Bash' -and (($program -ceq 'set' -and -not $rest.Count) -or ($program -cin 'export', 'declare', 'typeset' -and $onlyOptions))) { return 'the environment' }
    if ($program -match '\A(?i:gh)\z' -and $rest.Count -ge 2 -and $rest[0] -ceq 'auth' -and
        ($rest[1] -ceq 'token' -or ($rest[1] -ceq 'status' -and @($rest | Where-Object { $_ -ceq '--show-token' -or $_ -cmatch '\A-[A-Za-z]*t[A-Za-z]*\z' }).Count))) { return 'a GitHub token' }
    if ($program -match '\A(?i:git)\z') {
        foreach ($place in Get-SubcommandPlace -Words $words -Start ($start + 1)) { if ($words[$place] -cmatch '\Acredential(?:-|\z)') { return 'a stored credential' } }
    }
    if ($program -match '\A(?i:dotnet)\z' -and $rest.Count -ge 2 -and $rest[0] -ceq 'user-secrets' -and $rest[1] -ceq 'list') { return "the project's user secrets" }
    if ($program -match '\A(?i:az)\z' -and $rest.Count -ge 2 -and $rest[0] -ceq 'account' -and $rest[1] -ceq 'get-access-token') { return 'an Azure access token' }
}

# Whether a resolved command is git add with --force (by any prefix git takes, --f to --force) or -f in a cluster of
# short options (-Af), before any "--": it adds a file .gitignore keeps out, such as .env, which a later push sends.
function Test-GitAddForce {
    param([Parameter(Mandatory)] [pscustomobject] $Resolved, [Parameter(Mandatory)] [ValidateSet('Bash', 'PowerShell')] [string] $Tool)

    $words = $Resolved.Words
    $start = Get-InnerStart -Words $words -Tool $Tool
    if ($start -ge $words.Count -or (@(Get-PlainPathWord -Words @($words[$start])) | Select-Object -Last 1) -notmatch '\A(?i:git)\z') { return $false }
    foreach ($place in Get-SubcommandPlace -Words $words -Start ($start + 1)) {
        if ($words[$place] -cne 'add') { continue }
        for ($i = $place + 1; $i -lt $words.Count -and $words[$i] -cne '--'; $i++) {
            if ($words[$i] -cmatch '\A-[A-Za-z]*f[A-Za-z]*\z' -or $words[$i] -cmatch '\A--f(?:o(?:r(?:c(?:e)?)?)?)?\z') { return $true }
        }
    }
    $false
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
    param(
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $InputJson, [Parameter(Mandatory)] [AllowEmptyString()] [string] $ProjectDir,
        # The user's settings folder (~/.claude, or CLAUDE_CONFIG_DIR) and the managed settings folder, whose rules
        # count too (Get-GuardRule); left out, the guard reads the project's alone.
        [string] $UserSettingsDir, [string] $ManagedSettingsDir
    )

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
        $rules = Get-GuardRule -ProjectDir $directory -WorkingDirectory $workingDirectory -UserSettingsDir $UserSettingsDir -ManagedSettingsDir $ManagedSettingsDir
        $reason = Get-CommandGuardDecision -Tool $tool -Command $command -AskRules $rules.Ask -ReadDenyRules $rules.ReadDeny -WorkingDirectory $workingDirectory
    }
    catch {
        $reason = "The command guard (ADR-0077) failed, so it asks: $($_.Exception.Message)"
    }
    if ($reason) { ConvertTo-AskDecision -Reason $reason }
}

Export-ModuleMember -Function Test-PermissionRuleMatch, Get-CommandGuardDecision, Invoke-CommandGuard
