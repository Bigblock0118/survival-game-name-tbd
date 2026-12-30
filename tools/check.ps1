<#
.SYNOPSIS
Fail-fast local verification runner for Windows PowerShell (5.1+).

.DESCRIPTION
Runs fast Python static checks (gdlint, data_keys, doc_links, question_numbers)
before launching Godot --import and tests/smoke_test.gd so typos fail in seconds.

.EXAMPLE
.\tools\check.ps1 -Only smoke_voxel_look,smoke_voxel_pieces
.\tools\check.ps1 -SkipGodot
#>
param(
    [string[]]$Only = @(),
    [string]$Base = "origin/main",
    [switch]$SkipGodot,
    [switch]$SkipImport,
    [string]$Godot = ""
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Push-Location $RepoRoot

try {
    $steps = @(
        @("gdlint_changed", @("tools/lint/gdlint_changed.py", "--base", $Base)),
        @("data_keys", @(".github/scripts/data_keys.py")),
        @("doc_links", @(".github/scripts/doc_links.py")),
        @("question_numbers", @(".github/scripts/question_numbers.py", $Base))
    )

    foreach ($s in $steps) {
        $name = $s[0]
        $argsList = $s[1]
        Write-Host "== $name =="
        & python @argsList
        if ($LASTEXITCODE -ne 0) {
            Write-Error "$name failed with exit code $LASTEXITCODE"
            exit $LASTEXITCODE
        }
    }

    if ($SkipGodot) {
        Write-Host "== Static checks passed (Godot skipped) =="
        exit 0
    }

    $godotBin = $Godot
    if (-not $godotBin -and $env:GODOT_BIN) {
        $godotBin = $env:GODOT_BIN
    }
    if (-not $godotBin) {
        $candidates = @(
            (Join-Path $RepoRoot "..\engine\Godot_v4.8-stable_win64_console.exe"),
            (Join-Path $RepoRoot "..\..\engine\Godot_v4.8-stable_win64_console.exe"),
            (Join-Path $RepoRoot "..\..\..\engine\Godot_v4.8-stable_win64_console.exe"),
            (Join-Path $RepoRoot "..\Godot_v4.8-stable_win64_console.exe")
        )
        foreach ($c in $candidates) {
            if (Test-Path $c) {
                $godotBin = (Resolve-Path $c).Path
                break
            }
        }
    }
    if (-not $godotBin -or -not (Test-Path $godotBin)) {
        Write-Error "Godot 4.8 console binary not found. Pass -Godot <path> or set GODOT_BIN."
        exit 2
    }

    if (-not $SkipImport) {
        Write-Host "== Godot --import =="
        & $godotBin --headless --path . --import
        if ($LASTEXITCODE -ne 0) {
            Write-Error "Godot --import failed with exit code $LASTEXITCODE"
            exit $LASTEXITCODE
        }
    }

    Write-Host "== Godot smoke test =="
    $smokeArgs = @("--headless", "--path", ".", "-s", "res://tests/smoke_test.gd")
    $onlyList = ($Only | Where-Object { $_ -ne "" }) -join ","
    if ($onlyList -ne "") {
        $smokeArgs += @("--", "--only=$onlyList")
    }
    & $godotBin @smokeArgs
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
