# Exports the Windows build twice on Block's PC, without and with Godot's shader
# baker, and writes how long each export took and how big each build is.
#
#   powershell -ExecutionPolicy Bypass -File tools\export\bake_compare.ps1 `
#       -Godot "B:\gmae dev engine\engine\Godot_v4.8-stable_win64_console.exe"
#
# Run it from a clean clone of the branch (docs/benchmarks/block/README.md), after
# the Godot Windows export templates are installed (Editor > Manage Export Templates).
# The baker needs a real graphics card, so this runs WITHOUT --headless (a Godot
# window flashes while it exports); the baker is not supported in a headless export,
# and an editor on Linux can only bake Vulkan shaders, while the game uses
# Direct3D 12 on Windows (project.godot). That is why CI cannot make this build.
# Output: build\windows (preset "Windows Desktop") and build\windows-baked
# (preset "Windows Desktop (baked shaders)"), and bake_compare.txt in the clone.
param(
    [Parameter(Mandatory = $true)][string]$Godot
)
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
$report = Join-Path $root "bake_compare.txt"
$lines = @()
$lines += "Shader baker export comparison, $(Get-Date -Format s)"
$commit = "unknown (git not on PATH)"
if (Get-Command git -ErrorAction SilentlyContinue) { $commit = (git rev-parse --short HEAD) }
$lines += "Commit: $commit"

$ErrorActionPreference = "Continue"
& $Godot --headless --path $root --import 2>&1 | Out-Null
$ErrorActionPreference = "Stop"

$presets = @(
    @{ Name = "Windows Desktop"; Dir = "build\windows" },
    @{ Name = "Windows Desktop (baked shaders)"; Dir = "build\windows-baked" }
)
foreach ($p in $presets) {
    $dir = Join-Path $root $p.Dir
    if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
    New-Item -ItemType Directory -Force $dir | Out-Null
    $out = Join-Path $dir "StoneAndEmbers.exe"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    # Godot writes warnings to stderr; in Windows PowerShell 5.1 a redirected native
    # stderr line becomes an error record and would stop the script under "Stop".
    $ErrorActionPreference = "Continue"
    & $Godot --path $root --export-release $p.Name $out 2>&1 | ForEach-Object { "$_" } | Set-Content -Encoding utf8 -Path (Join-Path $dir "export.log")
    $ErrorActionPreference = "Stop"
    $sw.Stop()
    $exe = Get-Item $out
    $pck = Get-Item (Join-Path $dir "StoneAndEmbers.pck")
    $errors = (Select-String -Path (Join-Path $dir "export.log") -Pattern "ERROR" -SimpleMatch).Count
    $lines += ""
    $lines += $p.Name
    $lines += ("  export time: {0:N1} s" -f $sw.Elapsed.TotalSeconds)
    $lines += ("  exe: {0:N1} MB  pck: {1:N1} MB" -f ($exe.Length / 1MB), ($pck.Length / 1MB))
    $lines += "  lines with ERROR in the export log: $errors"
}
$lines | Tee-Object -FilePath $report
Write-Host "Written to $report. Next: tools\bench\first_start.ps1 on the two exes."
