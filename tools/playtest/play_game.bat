@echo off
rem Playtest launcher for a copy of the game run from its project files
rem (docs/design/updates.md). Put it in a folder of its own and start it there:
rem it downloads Godot 4.8 beside itself the first time, and keeps the game in
rem the folder "game" next to it.
rem  - The start screen's Update button downloads the newest main as update.zip
rem    here and starts this file again: it unpacks that into "game".
rem  - A game.zip (and game-part*.zip) dropped here with a new version.txt is
rem    unpacked too, the way Claude has copied builds to a playtest PC.
cd /d "%~dp0"
set GODOT=%~dp0Godot_v4.8-stable_win64.exe
set GODOTC=%~dp0Godot_v4.8-stable_win64_console.exe

if not exist "%GODOTC%" (
  echo Downloading Godot 4.8 stable from github.com ...
  curl.exe -L -o godot.zip "https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip"
  if errorlevel 1 goto fail
  tar -xf godot.zip
  if errorlevel 1 goto fail
  del godot.zip
  rem Give antivirus a moment to finish scanning the new programs.
  timeout /t 5 /nobreak >nul
)

rem A new folder with nothing in it yet takes the newest main from GitHub.
if not exist "game\project.godot" if not exist game.zip if not exist update.zip (
  echo Downloading the game from github.com ...
  curl.exe -L -o update.zip "https://codeload.github.com/Bigblock0118/survival-game-name-tbd/zip/refs/heads/main"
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

:fail
echo Something went wrong. Take a screenshot of this window and send it to Claude.
pause
exit /b 1
