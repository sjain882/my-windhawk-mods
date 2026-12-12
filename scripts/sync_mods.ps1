<#
.SYNOPSIS
    Sync local Windhawk mods into this repository.

.DESCRIPTION
    Reads mods.json, copies each mapped .wh.cpp source (stripping any local@ prefix
    from @id in the // ==WindhawkMod== header), extracts // ==WindhawkModReadme==
    1:1 into <mod-id>/README.md, and refreshes the table in the root README.md.

    Supports both PowerShell-style (-Add, -DryRun, -Discover, -SourceDir) and
    POSIX-style (--add, --dry-run, --discover, --source-dir) CLI flags.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string[]]$Add = @(),
    [switch]$DryRun,
    [switch]$Discover,
    [string]$SourceDir = 'C:\ProgramData\Windhawk\ModsSource',
    [Alias('h')]
    [switch]$Help,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$CliArgs
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Show-Usage {
    @"
Usage: sync_mods.ps1 [options]

Options:
  --add, -Add <mod-id>            Add a mod ID (or MOD_ID=PATH) to mods.json and sync it.
                                  Resolves local@<id>.wh.cpp (or <id>.wh.cpp) in --source-dir.
                                  May be specified multiple times.
  --dry-run, -DryRun              Preview changes without writing any files.
  --discover, -Discover           Discover and register unmapped local@*.wh.cpp files from ModsSource.
  --source-dir, -SourceDir <dir>  Windhawk ModsSource directory for --add/--discover
                                  (default: C:\ProgramData\Windhawk\ModsSource).
  --help, -Help, -h               Show this help message and exit.
"@ | Write-Output
}

$AddList = [System.Collections.Generic.List[string]]::new()
foreach ($entry in $Add) {
    $AddList.Add($entry)
}

# Parse POSIX-style double-dash arguments if supplied
if ($CliArgs) {
    for ($i = 0; $i -lt $CliArgs.Count; $i++) {
        $arg = $CliArgs[$i]
        switch -Wildcard ($arg) {
            '--add' {
                if ($i + 1 -ge $CliArgs.Count) {
                    throw "Option '--add' requires a value."
                }
                $i++
                $AddList.Add($CliArgs[$i])
            }
            '--add=*' {
                $AddList.Add($arg.Substring('--add='.Length))
            }
            '--dry-run' {
                $DryRun = $true
            }
            '--discover' {
                $Discover = $true
            }
            '--help' {
                $Help = $true
            }
            '--source-dir' {
                if ($i + 1 -ge $CliArgs.Count) {
                    throw "Option '--source-dir' requires a value."
                }
                $i++
                $SourceDir = $CliArgs[$i]
            }
            '--source-dir=*' {
                $SourceDir = $arg.Substring('--source-dir='.Length)
            }
            default {
                throw "Unknown argument: $arg. Run with --help for usage."
            }
        }
    }
}

if ($Help) {
    Show-Usage
    exit 0
}

$Utf8NoBom = [System.Text.UTF8Encoding]::new($false, $true)

$ModHeaderRegex = [regex]::new(
    '(//[ \t]*==WindhawkMod==[ \t]*\r?\n)(.*?)(//[ \t]*==/WindhawkMod==)',
    [System.Text.RegularExpressions.RegexOptions]::Singleline
)
$IdLocalPrefixRegex = [regex]::new(
    '^([ \t]*//[ \t]*@id[ \t]+)local@([^\r\n]*)',
    [System.Text.RegularExpressions.RegexOptions]::Multiline
)
$MetaFieldRegex = [regex]::new(
    '^[ \t]*//[ \t]*@(id|name|description)[ \t]+([^\r\n]+)',
    [System.Text.RegularExpressions.RegexOptions]::Multiline
)
$ReadmeSectionRegex = [regex]::new(
    '//[ \t]*==WindhawkModReadme==[ \t]*\r?\n(.*?)//[ \t]*==/WindhawkModReadme==',
    [System.Text.RegularExpressions.RegexOptions]::Singleline
)
$BlockCommentRegex = [regex]::new(
    '/\*(.*?)\*/',
    [System.Text.RegularExpressions.RegexOptions]::Singleline
)
$LeadingBlankLinesRegex = [regex]::new('^(?:[ \t]*\n)+')
$TrailingBlankLinesRegex = [regex]::new('(?:\n[ \t]*)+$')
$ModsListRegex = [regex]::new(
    '(<!-- MODS_LIST_START -->).*?(<!-- MODS_LIST_END -->)',
    [System.Text.RegularExpressions.RegexOptions]::Singleline
)

function Get-NormalizedPathKey {
    param([string]$PathValue)
    return [System.IO.Path]::GetFullPath($PathValue).TrimEnd('\', '/').ToLowerInvariant()
}

function ConvertTo-JsonStringLiteral {
    param([string]$Value)
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append('"')
    foreach ($ch in $Value.ToCharArray()) {
        $code = [int]$ch
        switch ($ch) {
            '"'  { [void]$sb.Append('\"') }
            '\'  { [void]$sb.Append('\\') }
            "`b" { [void]$sb.Append('\b') }
            "`f" { [void]$sb.Append('\f') }
            "`n" { [void]$sb.Append('\n') }
            "`r" { [void]$sb.Append('\r') }
            "`t" { [void]$sb.Append('\t') }
            default {
                if ($code -lt 0x20) {
                    [void]$sb.AppendFormat('\u{0:x4}', $code)
                } else {
                    [void]$sb.Append($ch)
                }
            }
        }
    }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function Format-ModsJsonBytes {
    param([System.Collections.Generic.Dictionary[string, string]]$Mods)
    $keys = [System.Collections.Generic.List[string]]::new($Mods.Keys)
    $keys.Sort([System.StringComparer]::Ordinal)

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('{')
    for ($i = 0; $i -lt $keys.Count; $i++) {
        $key = $keys[$i]
        $comma = if ($i -lt $keys.Count - 1) { ',' } else { '' }
        $keyJson = ConvertTo-JsonStringLiteral $key
        $valJson = ConvertTo-JsonStringLiteral $Mods[$key]
        $lines.Add("  ${keyJson}: ${valJson}${comma}")
    }
    $lines.Add('}')
    $text = ($lines -join "`n") + "`n"
    return $Utf8NoBom.GetBytes($text)
}

function Read-TextStripBom {
    param([byte[]]$Bytes)
    $text = $Utf8NoBom.GetString($Bytes)
    if ($text.Length -gt 0 -and [int]$text[0] -eq 0xFEFF) {
        return $text.Substring(1)
    }
    return $text
}

function Read-ModsJson {
    param([string]$ModsJsonPath)
    if (-not [System.IO.File]::Exists($ModsJsonPath)) {
        throw "Registry file not found: $ModsJsonPath"
    }

    $rawText = Read-TextStripBom ([System.IO.File]::ReadAllBytes($ModsJsonPath))
    $parsed = $rawText | ConvertFrom-Json
    if ($null -eq $parsed -or $parsed -is [System.Array] -or $parsed -is [string]) {
        throw "$ModsJsonPath must contain a JSON object mapping mod IDs to paths."
    }

    $mods = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    foreach ($prop in $parsed.PSObject.Properties) {
        if ($prop.Value -isnot [string]) {
            throw "Invalid entry in ${ModsJsonPath}: value for '$($prop.Name)' must be a string."
        }
        $mods[$prop.Name] = [string]$prop.Value
    }
    return $mods
}

function ConvertTo-NormalizedModId {
    param([string]$RawId)
    $modId = $RawId.Trim()
    if ($modId.EndsWith('.wh.cpp', [System.StringComparison]::Ordinal)) {
        $modId = $modId.Substring(0, $modId.Length - '.wh.cpp'.Length)
    }
    if ($modId.StartsWith('local@', [System.StringComparison]::Ordinal)) {
        $modId = $modId.Substring('local@'.Length)
    }
    if ([string]::IsNullOrEmpty($modId) -or $modId.Contains('/') -or $modId.Contains('\')) {
        throw "Invalid mod ID: '$RawId'"
    }
    return $modId
}

function Resolve-ModSource {
    param(
        [string]$Spec,
        [string]$ModsSourcePath
    )
    $eqIdx = $Spec.IndexOf('=')
    if ($eqIdx -ge 0) {
        $rawId = $Spec.Substring(0, $eqIdx)
        $rawPath = $Spec.Substring($eqIdx + 1).Trim()
        $modId = ConvertTo-NormalizedModId -RawId $rawId
        $expandedPath = if ($rawPath.StartsWith('~', [System.StringComparison]::Ordinal)) {
            $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($rawPath)
        } else {
            [System.IO.Path]::GetFullPath($rawPath)
        }
        if (-not [System.IO.File]::Exists($expandedPath)) {
            throw "Source file for mod '$modId' not found: $rawPath"
        }
        return [pscustomobject]@{ ModId = $modId; Path = $expandedPath }
    }

    $modId = ConvertTo-NormalizedModId -RawId $Spec
    $localCandidate = [System.IO.Path]::Combine($ModsSourcePath, "local@$modId.wh.cpp")
    if ([System.IO.File]::Exists($localCandidate)) {
        return [pscustomobject]@{ ModId = $modId; Path = [System.IO.Path]::GetFullPath($localCandidate) }
    }

    $directCandidate = [System.IO.Path]::Combine($ModsSourcePath, "$modId.wh.cpp")
    if ([System.IO.File]::Exists($directCandidate)) {
        return [pscustomobject]@{ ModId = $modId; Path = [System.IO.Path]::GetFullPath($directCandidate) }
    }

    throw "Source file for mod '$modId' not found in $ModsSourcePath (checked local@$modId.wh.cpp and $modId.wh.cpp)"
}

function Add-ModsById {
    param(
        [System.Collections.Generic.Dictionary[string, string]]$Mods,
        [System.Collections.Generic.List[string]]$AddSpecs,
        [string]$ModsSourcePath
    )
    $changed = $false
    Write-Output 'Adding mod(s) to mods.json:'
    foreach ($spec in $AddSpecs) {
        $resolved = Resolve-ModSource -Spec $spec -ModsSourcePath $ModsSourcePath
        $modId = $resolved.ModId
        $fullPath = $resolved.Path
        if ($Mods.ContainsKey($modId)) {
            if ((Get-NormalizedPathKey $Mods[$modId]) -eq (Get-NormalizedPathKey $fullPath)) {
                Write-Output "  [exists] $modId -> $($Mods[$modId])"
            } else {
                $Mods[$modId] = $fullPath
                $changed = $true
                Write-Output "  [update-mapping] $modId -> $fullPath"
            }
        } else {
            $Mods[$modId] = $fullPath
            $changed = $true
            Write-Output "  [add] $modId -> $fullPath"
        }
    }
    return $changed
}

function Find-LocalMods {
    param(
        [System.Collections.Generic.Dictionary[string, string]]$Mods,
        [string]$ModsSourcePath
    )
    if (-not [System.IO.Directory]::Exists($ModsSourcePath)) {
        throw "Windhawk ModsSource directory not found: $ModsSourcePath"
    }

    $mappedPaths = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($val in $Mods.Values) {
        [void]$mappedPaths.Add((Get-NormalizedPathKey $val))
    }

    $files = [System.IO.Directory]::GetFiles($ModsSourcePath, 'local@*.wh.cpp', [System.IO.SearchOption]::TopDirectoryOnly)
    [System.Array]::Sort($files, [System.Comparison[string]]{
        param($a, $b)
        [System.StringComparer]::Ordinal.Compare([System.IO.Path]::GetFileName($a), [System.IO.Path]::GetFileName($b))
    })

    $discovered = [System.Collections.Generic.List[object]]::new()
    foreach ($fullPath in $files) {
        $fileName = [System.IO.Path]::GetFileName($fullPath)
        if (-not ($fileName.StartsWith('local@', [System.StringComparison]::Ordinal) -and $fileName.EndsWith('.wh.cpp', [System.StringComparison]::Ordinal))) {
            continue
        }
        $modId = $fileName.Substring('local@'.Length, $fileName.Length - 'local@'.Length - '.wh.cpp'.Length)
        if ([string]::IsNullOrEmpty($modId)) {
            continue
        }
        $normKey = Get-NormalizedPathKey $fullPath
        if ($Mods.ContainsKey($modId) -or $mappedPaths.Contains($normKey)) {
            continue
        }
        $Mods[$modId] = $fullPath
        [void]$mappedPaths.Add($normKey)
        $discovered.Add([pscustomobject]@{ ModId = $modId; Path = $fullPath })
    }
    return ,$discovered
}

function Remove-LocalIdPrefix {
    param([string]$SourceText)
    return $ModHeaderRegex.Replace(
        $SourceText,
        [System.Text.RegularExpressions.MatchEvaluator]{
            param($m)
            $headerStart = $m.Groups[1].Value
            $headerBody = $m.Groups[2].Value
            $headerEnd = $m.Groups[3].Value
            $updatedBody = $IdLocalPrefixRegex.Replace($headerBody, '${1}${2}', 1)
            return $headerStart + $updatedBody + $headerEnd
        },
        1
    )
}

function Get-ModMetadata {
    param(
        [string]$SourceText,
        [string]$FallbackId
    )
    $meta = @{}
    $headerMatch = $ModHeaderRegex.Match($SourceText)
    if ($headerMatch.Success) {
        $headerBody = $headerMatch.Groups[2].Value
        foreach ($fieldMatch in $MetaFieldRegex.Matches($headerBody)) {
            $key = $fieldMatch.Groups[1].Value
            $value = $fieldMatch.Groups[2].Value.Trim()
            if (-not $meta.ContainsKey($key)) {
                $meta[$key] = $value
            }
        }
    }

    $metaId = if ($meta.ContainsKey('id')) { $meta['id'] } else { $FallbackId }
    if ($metaId.StartsWith('local@', [System.StringComparison]::Ordinal)) {
        $metaId = $metaId.Substring('local@'.Length)
    }
    $name = if ($meta.ContainsKey('name')) { $meta['name'] } else { $metaId }
    $description = if ($meta.ContainsKey('description')) { $meta['description'] } else { '' }

    return [pscustomobject]@{
        Id          = $metaId
        Name        = $name
        Description = $description
    }
}

function Get-ModReadme {
    param([string]$SourceText)
    $sectionMatch = $ReadmeSectionRegex.Match($SourceText)
    if (-not $sectionMatch.Success) {
        return $null
    }

    $commentMatch = $BlockCommentRegex.Match($sectionMatch.Groups[1].Value)
    if (-not $commentMatch.Success) {
        return $null
    }

    $content = $commentMatch.Groups[1].Value
    $content = $content.Replace("`r`n", "`n").Replace("`r", "`n")
    $content = $LeadingBlankLinesRegex.Replace($content, '')
    $content = $TrailingBlankLinesRegex.Replace($content, '')
    if ($content.Length -gt 0) {
        $content += "`n"
    }
    return $content
}

function Escape-MarkdownCell {
    param([string]$Text)
    return $Text.Replace('|', '\|')
}

function Build-ModsTable {
    param([System.Collections.Generic.List[object]]$Rows)
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('| Mod | Windhawk Repository | Source | Readme |')
    $lines.Add('| --- | --- | --- | --- |')
    foreach ($row in $Rows) {
        $modId = $row.ModId
        $metaId = $row.MetaId
        $name = Escape-MarkdownCell $row.Name
        $desc = Escape-MarkdownCell $row.Description
        $modCol = if ([string]::IsNullOrEmpty($desc)) { "**$name**" } else { "**$name**<br>$desc" }
        $repoCol = "[Windhawk Mod Page](https://windhawk.net/mods/$metaId)"
        $sourceCol = "[$modId.wh.cpp](./$modId/$modId.wh.cpp)"
        $readmeCol = if ($row.HasReadme) { "[README.md](./$modId/README.md)" } else { '—' }
        $lines.Add("| $modCol | $repoCol | $sourceCol | $readmeCol |")
    }
    return ($lines -join "`n")
}

function Get-RelativePosixPath {
    param(
        [string]$BasePath,
        [string]$TargetPath
    )
    $baseNorm = [System.IO.Path]::GetFullPath($BasePath).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $targetNorm = [System.IO.Path]::GetFullPath($TargetPath)
    if ($targetNorm.StartsWith($baseNorm, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $targetNorm.Substring($baseNorm.Length).Replace('\', '/')
    }
    return $TargetPath.Replace('\', '/')
}

function Test-ByteArraysEqual {
    param(
        [byte[]]$Left,
        [byte[]]$Right
    )
    if ($Left.Length -ne $Right.Length) {
        return $false
    }
    for ($i = 0; $i -lt $Left.Length; $i++) {
        if ($Left[$i] -ne $Right[$i]) {
            return $false
        }
    }
    return $true
}

function Write-IfChanged {
    param(
        [string]$TargetPath,
        [byte[]]$Data,
        [string]$RepoRoot,
        [bool]$IsDryRun
    )
    $relPath = Get-RelativePosixPath -BasePath $RepoRoot -TargetPath $TargetPath
    $existed = [System.IO.File]::Exists($TargetPath)
    if ($existed) {
        $existingBytes = [System.IO.File]::ReadAllBytes($TargetPath)
        if (Test-ByteArraysEqual -Left $existingBytes -Right $Data) {
            Write-Output "  [unchanged] $relPath"
            return
        }
    }

    $action = if ($existed) { 'update' } else { 'create' }
    if ($IsDryRun) {
        Write-Output "  [dry-run:$action] $relPath"
        return
    }

    $parentDir = [System.IO.Path]::GetDirectoryName($TargetPath)
    if (-not [System.IO.Directory]::Exists($parentDir)) {
        [void][System.IO.Directory]::CreateDirectory($parentDir)
    }
    [System.IO.File]::WriteAllBytes($TargetPath, $Data)
    Write-Output "  [$action] $relPath"
}

function Update-RootReadme {
    param(
        [string]$RootReadmePath,
        [System.Collections.Generic.List[object]]$Rows,
        [string]$RepoRoot,
        [bool]$IsDryRun
    )
    if (-not [System.IO.File]::Exists($RootReadmePath)) {
        throw "Root README.md not found: $RootReadmePath"
    }

    $existingBytes = [System.IO.File]::ReadAllBytes($RootReadmePath)
    $text = (Read-TextStripBom $existingBytes).Replace("`r`n", "`n").Replace("`r", "`n")

    if (-not $ModsListRegex.IsMatch($text)) {
        throw "Could not find <!-- MODS_LIST_START --> ... <!-- MODS_LIST_END --> markers in $RootReadmePath"
    }

    $tableMd = Build-ModsTable -Rows $Rows
    $replacement = "<!-- MODS_LIST_START -->`n$tableMd`n<!-- MODS_LIST_END -->"
    $updatedText = $ModsListRegex.Replace(
        $text,
        [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $replacement },
        1
    )
    $updatedBytes = $Utf8NoBom.GetBytes($updatedText)

    Write-Output 'Updating root README.md:'
    Write-IfChanged -TargetPath $RootReadmePath -Data $updatedBytes -RepoRoot $RepoRoot -IsDryRun $IsDryRun
}

try {
    $RepoRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
    $ModsJsonPath = [System.IO.Path]::Combine($RepoRoot, 'mods.json')
    $RootReadmePath = [System.IO.Path]::Combine($RepoRoot, 'README.md')

    $mods = Read-ModsJson -ModsJsonPath $ModsJsonPath
    $modsJsonDirty = $false

    if ($AddList.Count -gt 0) {
        $addResults = @(Add-ModsById -Mods $mods -AddSpecs $AddList -ModsSourcePath $SourceDir)
        if ($addResults.Count -gt 0) {
            for ($i = 0; $i -lt $addResults.Count - 1; $i++) {
                Write-Output $addResults[$i]
            }
            if ($addResults[$addResults.Count - 1] -eq $true) {
                $modsJsonDirty = $true
            }
        }
    }

    if ($Discover) {
        $discovered = Find-LocalMods -Mods $mods -ModsSourcePath $SourceDir
        if ($discovered.Count -gt 0) {
            Write-Output "Discovered $($discovered.Count) new local mod(s):"
            foreach ($item in $discovered) {
                Write-Output "  [discover] $($item.ModId) -> $($item.Path)"
            }
            $modsJsonDirty = $true
        } else {
            Write-Output 'No new local@*.wh.cpp mods discovered.'
        }
    }

    if ($modsJsonDirty) {
        $jsonBytes = Format-ModsJsonBytes -Mods $mods
        Write-IfChanged -TargetPath $ModsJsonPath -Data $jsonBytes -RepoRoot $RepoRoot -IsDryRun ([bool]$DryRun)
    }

    $sortedModIds = [System.Collections.Generic.List[string]]::new($mods.Keys)
    $sortedModIds.Sort([System.StringComparer]::Ordinal)

    $tableRows = [System.Collections.Generic.List[object]]::new()
    foreach ($modId in $sortedModIds) {
        $sourcePath = $mods[$modId]
        if (-not [System.IO.File]::Exists($sourcePath)) {
            throw "Source file for mod '$modId' not found: $sourcePath"
        }

        Write-Output "Syncing mod '$modId':"
        $sourceBytes = [System.IO.File]::ReadAllBytes($sourcePath)
        $sourceText = $Utf8NoBom.GetString($sourceBytes)

        $syncedSourceText = Remove-LocalIdPrefix -SourceText $sourceText
        $syncedSourceBytes = $Utf8NoBom.GetBytes($syncedSourceText)

        $modDir = [System.IO.Path]::Combine($RepoRoot, $modId)
        $targetCppPath = [System.IO.Path]::Combine($modDir, "$modId.wh.cpp")
        Write-IfChanged -TargetPath $targetCppPath -Data $syncedSourceBytes -RepoRoot $RepoRoot -IsDryRun ([bool]$DryRun)

        $readmeContent = Get-ModReadme -SourceText $syncedSourceText
        $hasReadme = ($null -ne $readmeContent)
        if ($hasReadme) {
            $targetReadmePath = [System.IO.Path]::Combine($modDir, 'README.md')
            $readmeBytes = $Utf8NoBom.GetBytes($readmeContent)
            Write-IfChanged -TargetPath $targetReadmePath -Data $readmeBytes -RepoRoot $RepoRoot -IsDryRun ([bool]$DryRun)
        } else {
            Write-Output "  [warn] No // ==WindhawkModReadme== block found for '$modId'"
        }

        $meta = Get-ModMetadata -SourceText $syncedSourceText -FallbackId $modId
        $tableRows.Add([pscustomobject]@{
            ModId       = $modId
            MetaId      = $meta.Id
            Name        = $meta.Name
            Description = $meta.Description
            HasReadme   = $hasReadme
        })
    }

    Update-RootReadme -RootReadmePath $RootReadmePath -Rows $tableRows -RepoRoot $RepoRoot -IsDryRun ([bool]$DryRun)
    if ($DryRun) {
        Write-Output 'Dry run complete. No files were modified.'
    } else {
        Write-Output 'Sync complete.'
    }
    exit 0
}
catch {
    [Console]::Error.WriteLine("Error: $($_.Exception.Message)")
    exit 1
}
