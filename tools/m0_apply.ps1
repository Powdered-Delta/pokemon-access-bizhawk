# M0 apply: move temp/trash per manifest (non-destructive: Move-Item only)
param(
    [string]$WorkspaceRoot = "",
    [string]$ManifestPath = ""
)

if (-not $WorkspaceRoot) {
    $WorkspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
}
if (-not $ManifestPath) {
    $ManifestPath = Join-Path $PSScriptRoot "..\temp\manifest.json"
}

$ErrorActionPreference = "Stop"
$bizhawk = Join-Path $WorkspaceRoot "pokemon-access-bizhawk"
$tempRoot = Join-Path $bizhawk "temp"
$trashRoot = Join-Path $bizhawk "_trash"

New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
New-Item -ItemType Directory -Path $trashRoot -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $trashRoot "root") -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $trashRoot "foreign-3d-assets") -Force | Out-Null

$manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

# Top-level moves first (avoid moving children before parents incorrectly)
$topOrder = @(
    @{ dest = "temp"; items = @("pokemon-access", "PokemonEmeraldAccess", "pokeemerald", "legacy", "docs", "REPO-ROOT.md") },
    @{ dest = "trash"; items = @("game", "sync-vba-rr.bat") }
)

foreach ($group in $topOrder) {
    foreach ($name in $group.items) {
        $src = Join-Path $WorkspaceRoot $name
        if (-not (Test-Path -LiteralPath $src)) {
            Write-Host "SKIP missing: $name"
            continue
        }
        if ($group.dest -eq "temp") {
            $dst = Join-Path $tempRoot $name
        }
        else {
            if ($name -eq "game") {
                $dst = Join-Path $trashRoot "game"
            }
            else {
                $dst = Join-Path (Join-Path $trashRoot "root") $name
            }
        }
        if (Test-Path -LiteralPath $dst) {
            Write-Host "SKIP exists: $dst"
            continue
        }
        Write-Host "MOVE temp/trash: $name -> $dst"
        Move-Item -LiteralPath $src -Destination $dst
    }
}

# Foreign 3d dirs already inside game if game was moved whole - no separate pass needed
# If game move failed partially, handle trash_foreign3d from manifest
$foreign = $manifest.entries | Where-Object { $_.dest -eq "trash_foreign3d" }
if ((Test-Path (Join-Path $WorkspaceRoot "game")) -and $foreign.Count -gt 0) {
    foreach ($e in $foreign) {
        $src = Join-Path $WorkspaceRoot ($e.relpath -replace "/", "\")
        if (-not (Test-Path -LiteralPath $src)) { continue }
        $dst = Join-Path (Join-Path $trashRoot "foreign-3d-assets") ($e.relpath -replace "/", "\")
        $dstParent = Split-Path $dst -Parent
        if (-not (Test-Path $dstParent)) { New-Item -ItemType Directory -Path $dstParent -Force | Out-Null }
        if (Test-Path -LiteralPath $dst) { continue }
        Write-Host "MOVE foreign3d: $($e.relpath)"
        Move-Item -LiteralPath $src -Destination $dst
    }
}

# Zero-byte report
$zero = $manifest.entries | Where-Object { $_.dest -eq "zero_byte" }
$zbPath = Join-Path $tempRoot "zero-byte-report.txt"
$lines = @(
    "# Zero-byte or all-NUL files at workspace root (not moved)",
    "Generated: $(Get-Date -Format o)",
    ""
)
foreach ($z in $zero) {
    $full = Join-Path $WorkspaceRoot $z.relpath
    $size = if (Test-Path $full) { (Get-Item $full).Length } else { "MISSING" }
    $lines += "$($z.relpath)  bytes=$size  all_nul=$($z.is_all_nul)"
}
$lines | Set-Content -LiteralPath $zbPath -Encoding UTF8
Write-Host "Wrote $zbPath"

Write-Host "Done."
