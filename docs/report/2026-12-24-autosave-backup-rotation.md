# Autosave rotation after an interrupted swap

First draft on `codex/autosave-backup-rotation` for review.
Rotation uses the same primary-first lookup as loading and promotes a lone backup to a regular numbered save.
The start menu smoke check follows the newest backup and the preceding autosave through rotation.
The save format and one-life restrictions are unchanged.
