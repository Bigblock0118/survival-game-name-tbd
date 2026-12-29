---
name: add-item
description: Add a new item, placed piece or world object to the game with everything it must come with. Use when a branch adds an item id, a recipe, a placed system or its art, guide page and tests.
---

# Add an item

An item merges with its data, art, guide page, tests and plan lines in one pull request.
The rules are "Engine and code" and "Workflow" in `CLAUDE.md`; this is the list to walk.

## Data

- The item goes in a new part file named for the feature, `data/items/<feature>.json`, holding `{"items": {...}}`.
  Edit `data/items.json` only to change what is already there.
- An id defined twice fails at startup and in CI: run `python3 .github/scripts/data_keys.py`.
- Numbers go in the data files, not in code.
- Renaming or removing an id means updating every place that uses it, and `GameData`'s validation, in the same branch.

## Art

- An inventory icon in `data/textures/<feature>.json` (the smoke test checks every item has one), and its look in the world.
- Every model and texture is blocky voxel (`docs/roadmap/art-and-textures.md`), following `docs/texture_style.md`.
- New art is shown to Block as a preview before it goes in.
- Add the art's provenance record in `docs/release/provenance/` (template in its `README.md`; method and third-party source only, the rest goes in the private vault).
- For sounds and textures, look at the free sources first (freesound.org, ambientcg.com, polyhaven.com, kenney.nl; CC0 or similar only; Block, 2026-12-22) and record each source and licence in the pull request and beside the files.

## Guide

- A field guide page, or an update to the system's page, in `data/guide/<feature>.json`.
- A new page is listed in its chapter in `data/guide_layout.json`, in reading order, with a line in its "about" saying what the page is for.
- Numbers with units are written as `{c:37}`, `{dc:10}`, `{m:5}` or `{cm:5}`, and in code go through `Units`.
- A picture (`{img:NAME}`) carries no numbers with units.

## Tips and hints

- A first-time tip in `data/tips/<feature>.json` (format in `docs/design/progression-hints.md`): one line of at most 110 characters, brought up by carrying the item (`have`), looking at its block or entity (`aim_block`, `aim_entity`) or a HUD badge (`status`).
- Every field guide page has a tip or a reason in `no_tip`: run `--only=smoke_first_tips`.
- A target box or right-click line for it (below), and check that older tips and hints are still true.

## Code

- Every world or inventory change goes through `GameAuthority.request_*`; the logic sits in a focused helper, not in `game_authority.gd`.
- A new placed system plugs in through `Systems` (`docs/design/system-registry.md`) and asks `PlacedThings.is_free` before it is set down.
- A target box or right-click hint goes in the system's helper in `scripts/ui/target_hints/`.
- A new `request_*` needs its override in `ReplicaAuthority` and an entry in `ReplicaAuthority.FORWARDED` (checklist in `docs/design/coop.md`).
- Read `.claude/rules/frame-time.md` and `.claude/rules/rendering.md` first: shared materials and meshes, short frames.

## Checks

- New behaviour gets smoke checks in the same branch, as a new row in `_steps()` that passes alone with `--only`.
- No free items: a new way of giving things back adds a round to `tests/smoke_no_free_items.gd`.
- `python3 tools/progression/progression_check.py` before and after: a new item under "Nothing gives" or "Nothing uses" needs a recipe, a source or a use, or a line in `tools/progression/allowed_gaps.txt` saying why not.
  `--against origin/main` is what CI runs, and fails on such an item.
- `python3 tools/progression/test_gaps.py` after: a new recipe, item, animal or plant that no test names shows there, so add the check that uses it or say in the pull request why not.
- Saved state changed: skill `bump-save-version`.

## Plan files

- The system's file in `docs/design/` (and a line in `docs/design/README.md` for a new system, in its sorted place).
- The part's file in `docs/roadmap/`, with status as it is on `main`.
- What was built and why, in the pull request description (no report file).
- Choices the plan doesn't cover: skill `open-question`.
