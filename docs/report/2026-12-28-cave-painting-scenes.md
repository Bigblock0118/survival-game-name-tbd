# Three more cave painting scenes

Asked for by Block (question 2522 (b), 2026-12-23): add waterbirds and fish, wolves round a deer, and a family round a fire alongside the five existing cave painting motifs.
Branch: `gemini/cave-painting-scenes` (draft pull request 1042).

## What the player sees

- Rare cave camps can now carry three additional red-ochre and charcoal paintings on their rock walls, copyable into the journal and paintable across a 2 by 2 face once copied:
  - Waterbirds and fish (`cave_waterbirds`, links to `entry:fishing`): two wading herons and two swimming ducks above a shoal of five fish.
  - Wolves round a deer (`cave_wolves_deer`, links to `entry:hunting`): four crouching charcoal wolves ringing a red-ochre stag.
  - A family round a fire (`cave_family_fire`, links to `entry:fire`): two tall adults and two small children seated round a bright red flame under a rock overhang.
- The five existing cave painting motifs are unchanged.

## How it works

- Added the three motif entries to `data/discovery.json` (`cave_camps.motifs`).
- Extended `tools/caves/cave_paintings.py` with drawing functions for `cave_waterbirds`, `cave_wolves_deer`, and `cave_family_fire`, an optional `--only` CLI filter so existing PNGs are not overwritten, `val=0` punching in `Pen.line`/`Pen.blob` for hollow outlines, and a serif font fallback for non-Linux systems.
- Generated only the six new PNGs (three 256x256 RGBA decals in `assets/textures/carvings/` and three 600x520 RGB sketches in `assets/guide/`) with `python tools/caves/cave_paintings.py --only cave_waterbirds,cave_wolves_deer,cave_family_fire` and imported them in Godot 4.8.
- Extended `tests/smoke_cave_camps.gd` to check that all eight motifs are defined, selectable across a sweep of `k`, and have decals, sketches, valid guide pages, and `Paint.cave_mark(id)` entries.
- Provenance recorded in `docs/release/provenance/2026-12-28-cave-painting-scenes.md`.

## How it was tested

- Ran Godot 4.8 `--headless --path . --import` (exit 0) and `--headless --path . -s res://tests/smoke_test.gd -- --only=smoke_cave_camps,smoke_carvings_clues,smoke_gen_fingerprint`: 70 passed, 0 failed.
- `smoke_gen_fingerprint` passed at `SaveSystem.VERSION` 105 without changes because cave painting motif selection is kept in world meta rather than saved chunks or entities.
- Re-ran `python tools/caves/cave_paintings.py --only cave_waterbirds,cave_wolves_deer,cave_family_fire` (Pillow 13.0.0) and re-imported in Godot (exit 0; only the six new PNGs were reimported).
- Visually checked a side-by-side preview sheet of all eight motifs (both rock decals on a stone tone and journal sketches) for clarity and style match.
- Static checks run: `python tools/lint/gdlint_changed.py`, `python .github/scripts/data_keys.py`, and `python .github/scripts/doc_links.py`.

## What is left

- Pull request 1042 is left as a draft for Block to inspect the new cave painting scenes before merging.
