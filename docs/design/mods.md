# Mods: data-only mods from a folder

Decided by Block, 2026-12-24 ("Build the mods folder now"); plan in `docs/roadmap/mods.md`.
Code: `scripts/data/mods.gd` (`Mods`), with the merges in `DataParts`; checks in `tests/smoke_mods.gd`.

## What a mod is

A mod is a folder in the mods folder, `user://mods` (beside `user://saves`, Block, question 82601; on Windows `%APPDATA%\Godot\app_userdata\Stone and Embers\mods`).
The folder's name is the mod's id; a folder whose name starts with `.` or `_` is skipped, so renaming one turns it off.
It holds data only, never scripts: the game reads just these files of it.

- `mod.json` (optional): `{"name": "Shown name", "version": "1.0", "about": "..."}`; the name is shown on the start screen and in messages.
- `items.json`: `{"items": {id: {...}}}`, written like `data/items.json`'s items (a `data/items/` part).
- `recipes.json`: `{"recipes": {id: {...}}}`, written like the recipes in `data/recipes/`.
- `guide.json`: `chapters`, `sources` and `search_words`, like a `data/guide/` part: a chapter the game has gets the pages at its end, a new chapter needs a `title`.
- `textures.json`: `{"items": {id: "icons/name"}}`: an inventory icon for one of the mod's own items, a PNG in the mod's folder given without `.png`. Icons only in this step: a mod has no blocks, entity looks or 3D models.

Keys starting with `_` are notes, as in the game's own files.

## How mods load

`GameData.reload_data` reads the game's data and its parts, then merges each mod in folder-name order through the same merges (`Mods.merge_data`, `DataParts.merge_items`, `merge_recipes`, `merge_guide`), so an id the game or an earlier mod already has is refused, never replaced.
A mod with any error is left out whole, nothing of it kept (Block, question 82602): a file that doesn't parse, an unknown key, an id defined twice, an icon for an item that isn't the mod's own, or a picture that is missing or won't load.
Then the game's checks run on everything together.
Startup checks the merged item ids used by processing, camps, seeds and stations, plus live species, recipe and stage tool forms and recipe metals. An error names the data file, key and unknown id.
Action lists also check their item, material, plant, block and tool action names. A carried copper prefix must match at least one item id.
If the data with mods has errors the game's own data doesn't, the mods are tried one at a time in name order (each on top of those kept so far), and each one that adds errors is left out with them as its reasons; with no mods, or no errors, the data is loaded once.
So a mod left out never shows as a game data error, and `GameData.errors()` stays the game's own.
`BlockTextures` merges the loaded mods' icons as full paths (`Mods.merge_textures`) and draws them from the plain PNG (`Image.load_from_file`), since files outside the project aren't imported.

The mods loaded and those left out, with up to four reasons each, are kept in `Engine` metadata (`Mods.loaded`, `Mods.skipped`).
The start screen shows "Mods: ..." and a line per mod left out above the save version (`Mods.status_line`), and play opens with the same lines as messages (`Mods.problems`).

## Co-op

The loaded mods count in the co-op data fingerprint: `CoopBuild.data_print` joins `Mods.fingerprint()` (every file of every loaded mod, in name order, `.json` line ends dropped) into the game data's, and with no mods it is the game's alone.
The hello's build (`CoopBuild.info`) also names the mods, and a join refused for different data says which mods each side has.
Each player loads their own mods; nothing is sent between them.

## Saves

A save lists the mods loaded when it was made (`"mods"` in `SaveSystem.snapshot`, `Mods.for_save`; Block, question 82603).
Loading it with other mods still opens the world, and play starts with a message naming the mods missing now and the ones added since (`Mods.save_note`, `load_game`'s `mods_note`).
Things from a missing mod stay in the world under their ids and show by their id, since `GameData.item` gives `{}` for an unknown id; nothing removes them.

## Tests

The smoke test reads mods from `user://smoke_no_mods`, so a developer's own mods don't change a run; `smoke_mods` makes its own folder of a good mod and broken ones and checks each case.
The boot and walk tests run the real game, with whatever mods the machine has.

## Not built

Mods with scripts and the Steam Workshop are not part of this step (Block, 2026-12-24).
Where the folder is, what a broken mod does and saves noting their mods were answered by Block (questions 82601 to 82603, `docs/questions/q82600-mods.md`).
