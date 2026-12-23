# Save menu backup recovery (2026-12-23, Block)

**Status:** First draft on branch `codex/save-menu-backup-recovery` (pull request 646), awaiting Claude Code review and CI.

## Why

The atomic writer keeps the previous save as a `.bak` while swapping in the new file.
If the game stops between the two renames, `SaveSystem.load_game` can read the backup, but `SaveSlots.saves` used to list only primary files, so a world with just a backup could not be opened through Continue or Load.

## First draft

- Use the same file-resolution helper in the loader and the world's list of saves.
- For each manual or rolling autosave slot, prefer its primary; otherwise show its backup using the normal slot path and the backup's modification time, so the loader can find it and the newest available save is chosen.
- Mark the newest save in the world's description and mark older backups in their labels.
- Discovery is read-only; do not count temporary files or list both a primary and its backup as separate saves.
- Keep world-version and one-life restrictions as before.
- No change to the save format, version, writer or autosave rotation.
- Recovery is for a missing primary, not an existing damaged primary or an unfinished temporary file.

## Verification

- Isolated Godot regression: before the fix 4 passed and 9 failed, reproducing the missing world and disabled menu actions; after the fix and two additional older-save menu checks, 15 passed and 0 failed.
- The start menu smoke test exercises manual and rolling autosave backups, selection, timestamps, primary preference, read-only discovery, version restrictions and one-life restrictions.
- The review-fixes smoke test now writes a real save, simulates the interrupted swap and loads the backup through the canonical path selected by the world menu, checking the saved camera position.
- JSON data and question-number checks passed.
- Targeted Godot smoke test (`test_save_load,smoke_start_menu,smoke_review_fixes`): 132 passed, 0 failed, exit 0.
- The boot test flagged a HUD timing check (meters refreshed 13 of 30 frames, expected 1 to 10) during the concurrent local run.
  No HUD timing code changed here; the cause is not established and the boot test needs a clean rerun before merge.
- GDScript lint passed on the initial PR commit; full smoke shards and the final PR checks remain the CI gate.
