---
name: bump-save-version
description: Bump SaveSystem.VERSION and rewrite the generation golden file. Use when a branch changes the save format or what the world seed generates, when the smoke_gen_fingerprint step or the save version CI check fails, or just before marking such a pull request ready.
---

# Bump the save version

The rule is "Hold no save version numbers" in `CLAUDE.md` (Block, question 4600).

## When

- The save format changed: a new saved field, a renamed key, a changed meaning.
- What the seed generates changed: `smoke_gen_fingerprint` fails until the version is bumped and the golden file is written again.
- New block states and data that generation doesn't use need no bump.

## Steps

Do this in the branch's last merge of main before it is marked ready, not earlier.

1. Merge main and read its number.
   ```
   git fetch origin && git merge origin/main
   git show origin/main:scripts/save/save_system.gd | grep "const VERSION"
   ```
2. Write exactly main's number plus one in `scripts/save/save_system.gd`.
   The line stays a bare number: `const VERSION := N`, with nothing beside it.
3. Write the golden file again and commit it with the bump.
   ```
   godot --headless --path . --import
   godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_gen_fingerprint --write-generation-golden
   git diff --stat tests/golden/generation.txt
   ```
   Only the `save_version` line changes unless the branch changes generation.
   It can only be written on Linux.
4. Add the step that carries the last version's saves forward in `SaveMigrations.steps` when the old data can be filled with safe values.
   It is required once `SaveMigrations.PROMISED_FROM` is set (`docs/design/save-versions.md`).
5. Say why in the branch's own report file in `docs/report/` and in the pull request, never in a shared list.
6. Check who else takes a number: `python3 .github/scripts/pr_overlap.py --paths scripts/save/save_system.gd`.

## Before the merge

A pull request that was green when another bump merged is not tested again by itself.
Check that main's number has not moved since its last run; if it has, merge main, take the next number, and write the golden file again.
When two branches both changed the golden file, merge main and write it again instead of picking a side.
