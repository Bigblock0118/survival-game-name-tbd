---
name: bump-save-version
description: Bump SaveSystem.VERSION and rewrite the generation golden file. Use when a branch changes the save format or what the world seed generates, when the smoke_gen_fingerprint step or the save version CI check fails, or just before marking such a pull request ready.
---

# bump-save-version

This skill's steps are kept in one file for every agent: `.claude/skills/bump-save-version/SKILL.md`.
Open that file now and follow it.
The rules are in `CLAUDE.md`, which is right where a skill and it differ.

Written by `python3 .github/scripts/agent_skills.py`: change the real file, then run the script again.
