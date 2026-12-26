@echo off
rem Playtest launcher for a copy of the game run from its project files
rem (docs/design/updates.md). Put it in a folder of its own and start it there:
rem it downloads Godot 4.8 beside itself the first time, and keeps the game in
rem the folder "game" next to it.
rem  - The start screen's Update button downloads the newest signed update as
rem    update.zip here and starts this file again: it unpacks that into "game".
rem  - Godot's download is checked against Godot's own published SHA-512, and
rem    the first copy of the game against the update signing key (the same
rem    check the game makes, done here by PowerShell from the end of this file).
rem  - A game.zip (and game-part*.zip) dropped here with a new version.txt is
rem    unpacked too, the way Claude has copied builds to a playtest PC.
cd /d "%~dp0"
set GODOT=%~dp0Godot_v4.8-stable_win64.exe
set GODOTC=%~dp0Godot_v4.8-stable_win64_console.exe
rem SHA-512 of Godot_v4.8-stable_win64.exe.zip from Godot's SHA512-SUMS.txt.
set GODOT_SHA512=77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a

if not exist "%GODOTC%" (
  echo Downloading Godot 4.8 stable from github.com ...
  curl.exe -fL -o godot.zip "https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip"
  if errorlevel 1 goto fail
  powershell -NoProfile -Command "if ((Get-FileHash -Algorithm SHA512 -LiteralPath 'godot.zip').Hash -ne $env:GODOT_SHA512) { exit 1 }"
  if errorlevel 1 (
    del godot.zip
    echo The Godot download doesn't match Godot's published checksum, so it was deleted.
    goto fail
  )
  tar -xf godot.zip
  if errorlevel 1 goto fail
  del godot.zip
  rem Give antivirus a moment to finish scanning the new programs.
  timeout /t 5 /nobreak >nul
)

rem A new folder with nothing in it yet takes the newest signed update.
if not exist "game\project.godot" if not exist game.zip if not exist update.zip (
  call :first
  if errorlevel 1 goto fail
)
if exist update.zip goto update

set NEED=0
if not exist "game\project.godot" set NEED=1
if not exist "game\version.txt" set NEED=1
if exist version.txt if exist "game\version.txt" fc /b version.txt "game\version.txt" >nul || set NEED=1
if not exist game.zip set NEED=0
if "%NEED%"=="1" (
  echo Unpacking the latest game version ...
  if exist game rmdir /s /q game
  mkdir game
  tar -xf game.zip -C game
  if errorlevel 1 goto fail
  rem Big model files come in extra parts (game-part1.zip, game-part2.zip, ...).
  for %%Z in (game-part*.zip) do (
    tar -xf "%%Z" -C game
    if errorlevel 1 goto fail
  )
  call :import
  if errorlevel 1 goto fail
  if exist version.txt copy /y version.txt "game\version.txt" >nul
)
goto start

:update
echo Installing the update ...
rem Let the game that asked for it finish closing.
timeout /t 3 /nobreak >nul
if exist game rmdir /s /q game
mkdir game
rem GitHub's zip keeps everything in one top folder: drop it.
tar -xf update.zip -C game --strip-components=1
if errorlevel 1 goto fail
del update.zip
call :import
if errorlevel 1 goto fail
rem Mark it so an older game.zip here isn't unpacked over it.
if exist version.txt copy /y version.txt "game\version.txt" >nul
if not exist version.txt copy /y update.txt "game\version.txt" >nul
if exist update.txt del update.txt

:start
if not exist "game\project.godot" goto fail
echo Starting the game ...
rem Each window writes its own log: logs\window_<date>_<time>.log
set LOGDIR=%APPDATA%\Godot\app_userdata\Stone and Embers\logs
if not exist "%LOGDIR%" mkdir "%LOGDIR%"
for /f %%T in ('powershell -NoProfile -Command "Get-Date -Format yyyy-MM-dd_HH-mm-ss"') do set STAMP=%%T
start "" "%GODOT%" --path game --rendering-driver d3d12 --log-file "%LOGDIR%\window_%STAMP%.log" -- --launcher="%~f0"
exit /b 0

:import
echo Importing, this takes a few seconds ...
"%GODOTC%" --headless --path game --import
if not exist "game\.godot\global_script_class_cache.cfg" (
  timeout /t 5 /nobreak >nul
  "%GODOTC%" --headless --path game --import
)
if not exist "game\.godot\global_script_class_cache.cfg" exit /b 1
exit /b 0

:first
echo Downloading the game from github.com ...
if exist update.json del update.json
curl.exe -fL -o update.json "https://github.com/Bigblock0118/survival-game-name-tbd/releases/download/game-update/update.json"
if errorlevel 1 exit /b 1
set ZIPURL=
set ZIPSUM=
set ZIPCOMMIT=
for /f "tokens=1-3" %%a in ('powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((Get-Content -Raw -LiteralPath '%~f0') -split ('#=PS' + '=#'))[1]"') do (
  set "ZIPURL=%%a"
  set "ZIPSUM=%%b"
  set "ZIPCOMMIT=%%c"
)
del update.json
if not defined ZIPCOMMIT (
  echo The update isn't signed with the game's update key, so it wasn't downloaded.
  exit /b 1
)
curl.exe -fL -o update.zip.part "%ZIPURL%"
if errorlevel 1 exit /b 1
powershell -NoProfile -Command "if ((Get-FileHash -Algorithm SHA256 -LiteralPath 'update.zip.part').Hash -ne $env:ZIPSUM) { exit 1 }"
if errorlevel 1 (
  del update.zip.part
  echo The download doesn't match its signed checksum, so it was deleted.
  exit /b 1
)
ren update.zip.part update.zip
>update.txt echo %ZIPCOMMIT%
exit /b 0

:fail
echo Something went wrong. Take a screenshot of this window and send it to Claude.
pause
exit /b 1

rem Below is PowerShell, never run by cmd: :first reads it from this file. It
rem checks update.json's signature with the update key (the same PEM as
rem scripts/update/update_key.pem) and prints the zip's address, SHA-256 and
rem commit, or nothing when the update isn't signed with that key.
#=PS=#
$ErrorActionPreference = 'Stop'
$pem = @'
-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEA2WqX4q+Ki69Y8nOKhUh7
K7cQj4JBmmXXGo2KeWk1TaGfaTKJGYcWL+eUWxl9cHhGOFROm1f1KshIGTlA93Lk
iJVcHpyHRnD88QMHhisIhLPlOkozRaQLAopFOH3hYurbksBw29XHUkYZKoUh/ben
Z4sWx5UpgUIQKVreRrLDipMVK0KmoypCKiUzEEiYsCMyzpbWaOfFnL0rI8a45udv
DeOkMoek+YSOI4Zl5vSpYzUvy/vtDA8u6PvRT+oZdpkIyaoTe6XvXGBfYW0kTw3R
2FqkzvXLoxYDZnZmY3Be16FAnca25k3Lxaw1eU0nT5VahroT6EXMdQ/gd/ULgQd1
WOnHjtkOsogtrzf2lBYqbQKyMxUEJ8YVQIQPxSrqXltRJdLM8e271/l01xCRKgr5
hyysJPiSThv4Cycp7hwU7E3S10mF1z9P2abLw8g1NH8WtUfgqU4eZxtRoXDo3kPM
3E7CvCET0P5BAq2vjZGL4le3YxQ7NHxtpX2iHwz2dN13AgMBAAE=
-----END PUBLIC KEY-----
'@
function Read-Len([byte[]]$b, [ref]$i) {
  $l = [int]$b[$i.Value]; $i.Value++
  if ($l -band 0x80) {
    $n = $l -band 0x7f; $l = 0
    for ($k = 0; $k -lt $n; $k++) { $l = $l * 256 + $b[$i.Value]; $i.Value++ }
  }
  return $l
}
function Read-Int([byte[]]$b, [ref]$i) {
  if ($b[$i.Value] -ne 2) { throw 'not an integer' }
  $i.Value++
  $l = Read-Len $b $i
  $v = $b[$i.Value..($i.Value + $l - 1)]; $i.Value += $l
  while ($v.Length -gt 1 -and $v[0] -eq 0) { $v = $v[1..($v.Length - 1)] }
  return [byte[]]$v
}
try {
  $body = ($pem -replace '-----[A-Z ]+-----', '') -replace '\s', ''
  if ($body -eq '') { exit 1 }
  $der = [Convert]::FromBase64String($body)
  # SubjectPublicKeyInfo: SEQUENCE { SEQUENCE { rsaEncryption, NULL }, BIT STRING { RSAPublicKey } }
  $i = 0
  if ($der[$i] -ne 0x30) { exit 1 }; $i++; $null = Read-Len $der ([ref]$i)
  if ($der[$i] -ne 0x30) { exit 1 }; $i++; $l = Read-Len $der ([ref]$i); $i += $l
  if ($der[$i] -ne 0x03) { exit 1 }; $i++; $null = Read-Len $der ([ref]$i); $i++
  if ($der[$i] -ne 0x30) { exit 1 }; $i++; $null = Read-Len $der ([ref]$i)
  $p = New-Object System.Security.Cryptography.RSAParameters
  $p.Modulus = Read-Int $der ([ref]$i)
  $p.Exponent = Read-Int $der ([ref]$i)
  $rsa = [System.Security.Cryptography.RSA]::Create()
  $rsa.ImportParameters($p)
  $f = Get-Content -Raw -LiteralPath 'update.json' | ConvertFrom-Json
  $m = [Convert]::FromBase64String([string]$f.manifest)
  $s = [Convert]::FromBase64String([string]$f.sig)
  $ok = $rsa.VerifyData($m, $s, [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
  if (-not $ok) { exit 1 }
  $d = [Text.Encoding]::UTF8.GetString($m) | ConvertFrom-Json
  if ($d.kind -ne 'source' -or $d.zip -notmatch '^https://\S+$' -or $d.sha256 -notmatch '^[0-9a-fA-F]{64}$' -or $d.commit -notmatch '^[0-9a-fA-F]{7,40}$') { exit 1 }
  Write-Output ('{0} {1} {2}' -f $d.zip, $d.sha256, $d.commit)
} catch { exit 1 }
