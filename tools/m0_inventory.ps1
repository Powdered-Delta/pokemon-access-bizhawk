# M0 workspace inventory (read-only scan). Output: temp/manifest.json
param(
    [string]$WorkspaceRoot = "",
    [string]$OutPath = ""
)

if (-not $WorkspaceRoot) {
    $WorkspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
}
if (-not $OutPath) {
    $OutPath = Join-Path $PSScriptRoot "..\temp\manifest.json"
}

$ErrorActionPreference = "Stop"
$bizhawk = Join-Path $WorkspaceRoot "pokemon-access-bizhawk"
$skipNames = @(
    "pokemon-access-bizhawk", ".git", "BizHawk", "BizHawk-2.11-win-x64",
    "vba-rerecording", "GBA_Graphics_Editor", "mcp-vba-rr-bridge", "mcp-vba-rr-ipc",
    "VBA-RRgame", "VBA-RRmessage", "VBA-RRregistry-cache", "VBA-RRsounds",
    ".claude", ".codex", "openspec"
)

function Test-AllNul([string]$path) {
    $len = (Get-Item -LiteralPath $path).Length
    if ($len -eq 0) { return $true }
    $fs = [System.IO.File]::OpenRead($path)
    try {
        $buf = New-Object byte[] 8192
        while (($read = $fs.Read($buf, 0, $buf.Length)) -gt 0) {
            for ($i = 0; $i -lt $read; $i++) {
                if ($buf[$i] -ne 0) { return $false }
            }
        }
        return $true
    }
    finally { $fs.Close() }
}

function Test-Foreign3dDir([string]$dirPath) {
    $markers = @("*.mdl", "*.dds", "model.prefab", "moblod.xml", "*.materiallist")
    foreach ($pat in $markers) {
        if (Get-ChildItem -LiteralPath $dirPath -Filter $pat -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1) {
            return $true
        }
    }
    return $false
}

function Get-Dest([string]$rel, [string]$fullPath, [bool]$isDir) {
    $name = Split-Path $rel -Leaf
    if ($rel -match "^pokemon-access-bizhawk/") { return "keep" }
    if ($rel -eq "DISCUSSION_2026-02-25.md" -or $rel -eq "SPEC_SUMMARY.md") { return "zero_byte" }
    if ($rel -in @("pokemon-access", "PokemonEmeraldAccess", "pokeemerald", "legacy", "docs")) { return "temp" }
    if ($rel -eq "REPO-ROOT.md") { return "temp" }
    if ($rel -eq "sync-vba-rr.bat") { return "trash" }
    if ($rel -eq ".gitignore") { return "skip" }
    if ($rel -like "*.gba") { return "skip" }
    if ($rel -eq "game") { return "trash" }
    if ($rel -like "game/*") {
        if ($rel -match "^game/firered/en/[^/]+$" -and $isDir) {
            $leaf = ($rel -split "/")[-1]
            $std = @("chars.lua", "maps.lua", "memory.lua", "sprites.lua")
            if ($leaf -notin $std) {
                if (Test-Foreign3dDir $fullPath) { return "trash_foreign3d" }
            }
        }
        if ($rel -match "^game/gold/fr/[^/]+$" -and $isDir) {
            $leaf = ($rel -split "/")[-1]
            if ($leaf -notmatch "\.lua$") {
                if (Test-Foreign3dDir $fullPath) { return "trash_foreign3d" }
            }
        }
        return "trash"
    }
    return "skip"
}

$entries = @()
$rootItems = Get-ChildItem -LiteralPath $WorkspaceRoot -Force
foreach ($item in $rootItems) {
    if ($item.Name -in $skipNames) { continue }
    $rel = $item.Name
    $dest = Get-Dest $rel $item.FullName $item.PSIsContainer
    $entry = [ordered]@{
        relpath = $rel
        bytes   = if ($item.PSIsContainer) { $null } else { $item.Length }
        is_dir  = $item.PSIsContainer
        dest    = $dest
    }
    if (-not $item.PSIsContainer -and $item.Length -ge 0) {
        try { $entry.is_all_nul = Test-AllNul $item.FullName } catch { $entry.is_all_nul = $null }
        if ($entry.is_all_nul -eq $true) { $entry.dest = "zero_byte" }
    }
    $entries += $entry
}

# Scan foreign 3d under game/ (deep)
$gameRoot = Join-Path $WorkspaceRoot "game"
if (Test-Path $gameRoot) {
    Get-ChildItem -LiteralPath $gameRoot -Recurse -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $rel = $_.FullName.Substring($WorkspaceRoot.Length).TrimStart("\", "/") -replace "\\", "/"
        $d = Get-Dest $rel $_.FullName $true
        if ($d -eq "trash_foreign3d") {
            $entries += [ordered]@{
                relpath = $rel
                bytes   = $null
                is_dir  = $true
                dest    = "trash_foreign3d"
            }
        }
    }
}

$report = @{
    generated_at = (Get-Date).ToString("o")
    workspace    = $WorkspaceRoot
    summary      = @{
        keep          = ($entries | Where-Object dest -eq "keep").Count
        temp          = ($entries | Where-Object dest -eq "temp").Count
        trash         = ($entries | Where-Object dest -eq "trash").Count
        trash_foreign3d = ($entries | Where-Object dest -eq "trash_foreign3d").Count
        zero_byte     = ($entries | Where-Object dest -eq "zero_byte").Count
        skip          = ($entries | Where-Object dest -eq "skip").Count
    }
    entries = $entries
}

$outDir = Split-Path $OutPath -Parent
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
$report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $OutPath -Encoding UTF8
Write-Host "Wrote $($entries.Count) entries to $OutPath"
$report.summary | Format-List
