# First start of an exported build with no shader cache: how long until the window
# shows, and until the game goes quiet on the start screen. Run it on each of the
# two builds from tools\export\bake_compare.ps1 and compare.
#
#   powershell -ExecutionPolicy Bypass -File tools\bench\first_start.ps1 `
#       -Exe build\windows\StoneAndEmbers.exe, build\windows-baked\StoneAndEmbers.exe -Runs 3
#
# Before every run it deletes Godot's own shader cache folders in the game's user
# folder (shader_cache, vulkan, d3d12 under %APPDATA%\Godot\app_userdata\Stone and Embers)
# and %TEMP%\Godot\shader_cache; saves and settings are not touched. The graphics driver
# keeps its own cache too (NVIDIA: %LOCALAPPDATA%\NVIDIA\DXCache); add -ClearDriverCache
# to empty that as well, for a first start as a new player's PC would see it.
# WindowS is the time from launch until the game window exists, CpuAtWindowS the
# processor seconds the game had used by then, Cpu30S the processor seconds used
# in the first 30 s (the start screen plays a video, so it never goes fully idle).
# Each run ends after 30 s and closes the game it started.
param(
    [Parameter(Mandatory = $true)][string[]]$Exe,
    [int]$Runs = 3,
    [switch]$ClearDriverCache
)
$ErrorActionPreference = "Stop"
# `powershell -File ... -Exe a,b` hands over the one string "a,b" (the comma list only
# becomes an array when called from inside PowerShell), so split it here.
$Exe = @($Exe | ForEach-Object { $_ -split "," } | Where-Object { $_ })
$user =Join-Path $env:APPDATA "Godot\app_userdata\Stone and Embers"
$cacheDirs = @(
    (Join-Path $user "shader_cache"), (Join-Path $user "vulkan"), (Join-Path $user "d3d12"),
    (Join-Path $env:TEMP "Godot\shader_cache")
)
$driver = Join-Path $env:LOCALAPPDATA "NVIDIA\DXCache"

function Clear-Caches {
    foreach ($d in $cacheDirs) {
        if (Test-Path $d) { Remove-Item -Recurse -Force $d; Write-Host "  cleared $d" }
    }
    if ($ClearDriverCache -and (Test-Path $driver)) {
        Get-ChildItem $driver | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "  cleared $driver"
    }
}

# Another game or editor on the PC (a Claude session playing, a CI job) makes a
# run slower and looks like a result: wait for any other Godot or game process to
# end (never stop it), and alternate the builds so drift hits both alike.
function Wait-ForQuiet {
    $limit = (Get-Date).AddMinutes(10)
    while ((Get-Date) -lt $limit) {
        $busy = Get-Process | Where-Object { $_.ProcessName -like "Godot*" -or $_.ProcessName -like "StoneAndEmbers*" }
        if (-not $busy) { return }
        Write-Host ("  waiting for: " + (($busy | ForEach-Object { $_.ProcessName }) -join ", "))
        Start-Sleep -Seconds 15
    }
    Write-Host "  still busy after 10 minutes, measuring anyway (mark this run as noisy)"
}

$results = @()
for ($i = 1; $i -le $Runs; $i++) {
    foreach ($build in $Exe) {
        $full = (Resolve-Path $build).Path
        Wait-ForQuiet
        Clear-Caches
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $proc = Start-Process -FilePath $full -PassThru
        $window = $null
        $cpuAtWindow = $null
        while ($sw.Elapsed.TotalSeconds -lt 30 -and -not $proc.HasExited) {
            Start-Sleep -Milliseconds 250
            $proc.Refresh()
            if ($null -eq $window -and $proc.MainWindowHandle -ne 0) {
                $window = $sw.Elapsed.TotalSeconds
                $cpuAtWindow = $proc.TotalProcessorTime.TotalSeconds
            }
        }
        $cpu30 = if ($proc.HasExited) { $null } else { $proc.TotalProcessorTime.TotalSeconds }
        if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
        $row = [pscustomobject]@{
            Build = Split-Path (Split-Path $full) -Leaf; Run = $i
            WindowS = if ($window) { [math]::Round($window, 1) } else { "none" }
            CpuAtWindowS = if ($cpuAtWindow) { [math]::Round($cpuAtWindow, 1) } else { "none" }
            Cpu30S = if ($cpu30) { [math]::Round($cpu30, 1) } else { "none" }
        }
        $results += $row
        Write-Host ("{0} run {1}: window {2} s, cpu at window {3} s, cpu after 30 s {4} s" -f $row.Build, $i, $row.WindowS, $row.CpuAtWindowS, $row.Cpu30S)
        Start-Sleep -Seconds 3
    }
}
$out = Join-Path (Get-Location).Path "first_start.txt"
$results | Format-Table | Out-String | Tee-Object -FilePath $out
Write-Host "Written to $out"
