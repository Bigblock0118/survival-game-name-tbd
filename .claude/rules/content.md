---
paths:
  - "data/**"
  - "assets/**"
  - "tools/guide/**"
  - "scripts/gameplay/**"
  - "docs/release/**"
---

# Game content: data, items, art, tips and what may be given back

These rules were moved here word for word from `CLAUDE.md` (Block, 2026-12-28).
They bind every agent like `CLAUDE.md`; a session that adds content another way reads them first (skill `add-item`).

- **Game data lives in `data/*.json`** (blocks, materials, curing, items, quality, carrying, durability, test kit, recipes, survival, fire, animals, tool forms, maps, action motions and the field guide text) and is validated at startup by `GameData`.
  Tune numbers there, not in code.
- **New items, recipes, guide pages and art go in their own small file (Block, 2026-12-24, recipes 2026-12-28; `DataParts`).** `data/items.json`, `data/guide.json` and `data/textures.json` were edited by most open pull requests at once, so beside each the game also reads every `*.json` in `data/items/`, `data/guide/` and `data/textures/` (in name order) and merges it in.
  A branch that adds a feature's items, guide pages, sources, search words, icons, entity looks or models puts them in a new file named for the feature (`data/items/salt.json`, `data/guide/salt.json`, `data/textures/salt.json`) instead of adding lines to the big file; it edits the big file only to change what is already there.
  An items part holds `{"items": {...}}`; a textures part any of `blocks`, `entities`, `models` and `items`; a guide part `chapters` (a chapter id already there gets the pages at its end, a new one needs a `title`), `sources` and `search_words`.
  An id or key defined twice (in the big file and a part, or in two parts) fails at startup and in CI (`.github/scripts/data_keys.py`), so the first one is never silently replaced; keys starting with `_` are notes.
  The big files stay valid, and only the recipes have been moved out of theirs.
  Recipes are all in `data/recipes/*.json` (`{"recipes": {...}}`), a file for each goal of the pick list (`tools.json`, `building.json`, ...) and one for each new feature; `data/recipes.json` keeps the shared settings and `order`, which holds the older recipes in their old order (a new recipe needs no line there; one that is renamed or removed has its line changed too, or the game fails at startup).
  A new guide page is also listed in its chapter in `data/guide_layout.json`, in reading order, with a line in its "about" saying what the page is for (Block, 2026-12-25: the guide "more logically organized"); a page it doesn't list still shows, at the end of the chapter that takes its guide chapter id.
- **New items come with their art (decided by Block).** A branch that adds an item, placed piece or world object also adds its textures: an inventory icon in `data/textures.json` or the feature's own `data/textures/<feature>.json` (the smoke test checks every item has one) and its look in the world, following `docs/texture_style.md`.
  Block has the Python generator scripts that made the current art.
- **Tips and hints follow every added thing (Block, 2026-12-28: "make sure tips and hints follow through all added content").**
  A branch that adds content a player meets (an item, a block, an animal, a placed thing, a status or a system) gives it a first-time tip in its own `data/tips/<feature>.json`, shown the first time the thing is carried, looked at or felt, and says in the box under the crosshair what each key does at it (`docs/design/target-hints.md`).
  Every field guide page has a tip or a reason in `no_tip`, or `tests/smoke_first_tips.gd` fails; the format is in `docs/design/progression-hints.md`.
  When a change makes a tip or hint wrong, fix it in the same branch.
- **Field guide pictures** (`{img:NAME}` in `data/guide.json`, files in `assets/guide/`) are shown to Block as previews before they go in, like other new art, and carry no numbers with units: the page text carries those through `Units`.
  A branch that adds or changes a system also adds or updates its field guide page, with a picture where the mechanic is easier shown than told (asked for by Block, 2026-12-18); pictures are drawn by `tools/guide/guide_art.py`, `guide_art2.py` and `guide_art3.py`.
- **Every art pull request carries its provenance record (asked for by Block and Kyle, 2026-12-26).** A branch that adds or changes art or sound adds `docs/release/provenance/<yyyy-mm-dd>-<topic>.md`, saying only how it was made and naming any third-party source and its licence; who or what tool made it, which account or plan, approvals and anything unknown go in the private vault, not in the public repository (Block, 2026-12-26: the public repository carries as little as possible); the template and rules are in `docs/release/provenance/README.md`.
- **No free items (asked for by Kyle, 2026-12-23).** Placing a thing and taking it back, breaking it, letting it fall or taking it apart must never give back more than went in (Block found placed pieces giving back their whole stack, pull request 475; wood scraps laid as tinder came back as tinder bundles).
  `tests/smoke_no_free_items.gd` checks every placeable item on flat ground on its own; a branch that adds another way of giving things back (a placed system's take-down, parts coming back out, a piece that needs a frame or a wall to stand on) adds a round there, and watches for a stack's whole count being kept where one was meant.
- **Progression check (asked for by Block, 2026-12-24, from the project review): `python3 tools/progression/progression_check.py`.** A report of the items nothing gives and the items nothing uses, read from recipes and their outputs, items' own process fields (`boils_into`, `crushes_into`, ...), blocks' `yields` and `drops`, the other `data/*.json` files, quoted ids in `scripts/`, and the guide's `sources` and `{item:...}` links, including the per-feature parts in `data/items/` and `data/guide/`.
  Run it from the repository root before and after a branch that adds or removes items, recipes or sources; it prints the short report, and `--named`, `--terminal`, `--all`, `--category CAT`, `--evidence ITEM` and `--json` show more.
  The report itself never fails: it can't see an id that code builds from pieces, and a quoted id in a script means named, not given or used, so each line is a place to look, not proof.
  With `--against origin/main` it is a gate, which CI runs on every pull request (Block, 2026-12-28): it fails a branch that leaves an item with no giver (or only a guide sentence) or no use, a new item included.
  Such an item needs a recipe, a source or a use before it merges, or a line in `tools/progression/allowed_gaps.txt` saying why not.
- **Test gaps (chosen by Block on a card, 2026-12-26): `python3 tools/progression/test_gaps.py`.** A report of the recipes, items, animals, plants and `request_*` actions that no file under `tests/` names; `--group`, `--where ID` and `--json` show more.
  It only reports and never fails: a named id may still not be tested, and some tests walk every item or recipe without naming them, so each line is a place to look, not proof.
  A branch that adds a recipe, an item, an animal or a plant runs it afterwards: what the branch added should not be listed, or its pull request says why it is.
