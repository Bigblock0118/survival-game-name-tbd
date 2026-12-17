@echo off
rem Starts Claude Code on a local Ollama model for this repository
rem (see docs\local_ai.md). The settings below apply to this window only,
rem so Claude Code on your normal account is untouched elsewhere.
rem Usage: run_claude_local.bat [model]     default model: gemma4:12b
rem        set LEAN=1 first to skip CLAUDE.md (for a 32k context window).
setlocal
set MODEL=%~1
if "%MODEL%"=="" set MODEL=gemma4:12b
rem Must match the context length Ollama serves (OLLAMA_CONTEXT_LENGTH).
if "%CONTEXT%"=="" set CONTEXT=65536

set ANTHROPIC_BASE_URL=http://localhost:11434
set ANTHROPIC_AUTH_TOKEN=ollama
set ANTHROPIC_API_KEY=
set ANTHROPIC_MODEL=%MODEL%
set ANTHROPIC_DEFAULT_OPUS_MODEL=%MODEL%
set ANTHROPIC_DEFAULT_SONNET_MODEL=%MODEL%
set ANTHROPIC_DEFAULT_HAIKU_MODEL=%MODEL%
set CLAUDE_CODE_MAX_CONTEXT_TOKENS=%CONTEXT%
set CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
set CLAUDE_CODE_DISABLE_EXPLORE_PLAN_AGENTS=1
set CLAUDE_CODE_DISABLE_AUTO_MEMORY=1
if "%LEAN%"=="1" set CLAUDE_CODE_DISABLE_CLAUDE_MDS=1

cd /d "%~dp0"
claude --append-system-prompt "You are a small local model working on this Godot 4.8 GDScript game. Before your first edit, read CONVENTIONS.md and follow it. Work in small steps, read a file before editing it, run the smoke test after each change, and ask before committing or pushing."
endlocal
