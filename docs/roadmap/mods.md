# Mods: data-only mods from a folder

**Decided (Block, 2026-12-24):** the game reads data-only mods from a mods folder: items, recipes, field guide pages and textures, the same on both sides in co-op.
Block picked "Build the mods folder now" on a card asking "Add mods from a folder, data only, to the plan?", from the project review's second pass (ways to improve how we work, row on mods).
A mod is read by the same loader that merges the per-feature files in `data/items/`, `data/guide/` and `data/textures/` (`DataParts`), so an id a mod defines that the game or another mod already has is refused, never silently replaced.
Mods count in the co-op game data fingerprint (`CoopBuild.data_print`), so a host and a player joining need the same mods.

Not in this step (Block, 2026-12-24): mods with scripts, and the Steam Workshop.
A script mod would need a loader such as Godot Mod Loader, a plugin, which is proposed first under the plugin rule in `CLAUDE.md`.

## Status

- First draft on branch `claude/project-thread-csmbnf` (pull request to follow): the mods loader (`Mods`), recipes parts, mod pictures for item icons, the fingerprint, smoke checks, the design file `docs/design/mods.md` and a field guide page.
- Open questions: where the folder is, what a broken mod does at startup, and whether a save notes the mods it was made with (questions file to follow, numbered from the pull request).
