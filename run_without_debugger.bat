@echo off
rem Runs the game WITHOUT the Godot debugger, so world generation and meshing
rem use all worker threads (the editor F5 run attaches the debugger, which
rem serializes them). Edit the next line to point at your Godot 4.8 executable.
set GODOT=C:\Godot\Godot_v4.8-stable_win64.exe
"%GODOT%" --path "%~dp0."
