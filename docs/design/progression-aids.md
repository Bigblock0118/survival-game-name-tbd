# Progression aids: thoughts, camps, journal, teaching, carvings, clues (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Inspect thoughts (asked for by Block, first draft; the first of his six immersive progression aids, the rest planned in ROADMAP M6): `Thoughts` (`scripts/ui/thoughts.gd`) picks the character's remark about an item, tree, log, stump, plant, block, fire, carcass or water from `data/discovery.json` "thoughts" (validated by `GameData`), shown only while the other parts it involves are carried (`with` groups: item ids or `action:NAME`); the most specific wins.
  Inspect is its own key, I (Block, question 141): the player emits `inspected(target)` and main shows the thought (`HUD.thought`), or `Thoughts.nothing_text`; I at nothing inspects the held item; the inventory's details show the hovered item's thought.
  E is unchanged.
  Read-only (no `request_*`).
  Thought text carries no numbers (the smoke test checks).

- Abandoned camps (Block's progression aid 2, first draft): `Camps` (`scripts/world/camps.gd`, numbers and loot in `data/discovery.json` "camps") finds a few campsites in each 512 m region as it is built (`Camps.place_region`, after its trees; the first near the spawn) and returns their entities (a cold fire pit from `Fires.make_fire`, loot items, a snare trap) with the region's other generated entities.
  The lean-to's posts and wattle panel are stamped by `VoxelWorld.generate` and `regenerate_columns` (`Camps.stamp`) after the chunks are finished, keeping the item in per-block data like placed pieces and leaving the chunk unmodified.
  Sites are kept in the world's meta (`Camps.sites_of`).

- Journal (Block's progression aid 4, first draft): `Journal` (`scripts/gameplay/journal.gd`, texts in `data/discovery.json` "journal") keeps `players[pid]["journal"]` (`{"k", "h"}` once per key: `made:ID` from `Workpieces._finish`, `found:ID` from the authority's pickup, `fire` from `Fires` lighting, `kill:SPECIES` from `Hunting`, `shelter` and `camp` from `Journal.step` in the survival step).
  The field guide shows it as "Your journal" (`GuidePanel.journal_text`, set by main to `Journal.page_text` for `local_pid`), newest first under a suggestion from the player's own history.
  A new kind of entry is a `Journal.note` call where the thing happens plus a text in the data.

- Teaching in co-op (Block's progression aid 6, first draft): `Teaching.practice_amount` (from `Workpieces._practice`, on the authority) multiplies a learner's skill gain when another awake player within `near_m` is at least `min_gap` levels ahead in that skill (up to 1 + `max_bonus` at `full_gap`; `data/discovery.json` "teaching"); the current teacher per skill is kept in `players[pid]["taught"]` so the learner is told once; the teacher gains `teacher_share` of the learner's practice (Block, question 171).

- Rock carvings (Block's progression aid 3, first draft): `Carvings` (`scripts/world/carvings.gd`, motifs and numbers in `data/discovery.json` "carvings") finds a bare 2 by 2 limestone face at the outcrops of each region as it is built (`Carvings.place_region` from `VoxelWorld._build_region`; sites in the world's meta, nothing in the blocks; `Carvings.intact` hides a carving once its rock is dug).
  An outcrop whose search (`search_m` around it) reaches into a region not made yet waits for that region (`VoxelWorld._carve_wait`) instead of making it, so finding carvings never builds a region; for a region made in the background its columns fill on the worker threads and the face is looked for `CARVE_BUDGET_US` a frame (`Carvings.place_some`, `find_face_some`; the stutter pass, asked for by Block, 2026-12-19).
  The clue marks never fill ground to check a carving: one whose columns nobody has filled counts as untouched (`Carvings.untouched`).
  `WorldClues` (`scripts/entities/world_clues.gd`, a node from main) draws them as decals (`assets/textures/carvings/`); `Carvings.step` (from `Journal.step`) copies one into the journal (`carving:ID`) when the player stands in front of it, and the journal page shows its sketch (`assets/guide/carving_<id>.png`) and a link to the guide page it hints at.

- World clues (Block's progression aid 5, first draft; numbers in `data/discovery.json` "clues"): `WorldClues` twinkles chert nodules lying near water and builds the marks on stumps (the notch, back cut step and torn hinge, from `fall` and `cut`, which `Felling` keeps on the stump) and logs (split lines across the ends), added by `EntityViews._add_marks`.
  `PlaceClues` (`scripts/ui/place_clues.gd`) picks the building piece nearest to made that the held item goes into; the player draws its outline (grey, red edge) on the ground aimed at and emits what is missing, only while something is missing.
