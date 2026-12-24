# Beachcombing: what a gale throws up, shell hooks and beads (current design)

Asked for by Kyle (2026-12-24), from the coordinator's list of coast ideas, with his answers to questions 4950 and 4952 (`docs/questions/q4950-coast-survival.md`).
First draft on branch `claude/project-thread-e62qbz` (pull request 781).
When a branch changes this system, it updates this file in the same pull request.
Salt pans are in `docs/design/salt.md`.

## After a gale

- `Flotsam` (`scripts/gameplay/flotsam.gd`; numbers in `data/climate.json` "flotsam") runs in the authority's curing pass (every 5 real seconds), on the host.
- A gale is a game hour whose wind (`Weather.at`, 0 to 1) is at least `gale_wind` (0.8, about one gale every six game days).
- For each player within `near_shore_m` (120 m) of a sea shore (`Sea.shore_dist`), `last_gale_h` looks back over the hours to `look_back_h` (72) for the last gale and the calm hour that ended it; while one still blows nothing is laid.
- Each `square_m` (128 m) square of shore gets one wash per gale (`wash_once`): the gale's end hour is kept in `a.work` under `flotsam:<square>`, so it is saved, held only by the host, and a square visited again, or a second player, gets nothing more from that gale.
  A square no one came near gets the last gale's wash when a player first comes by, if it ended within `look_back_h`.
- The wash (`wash`) is laid from the seed, the square and the gale alone: up to `tries` spots within `spread_m` of the nearest shore point (`Sea.nearest_shore`), each on beach sand `line_m` (0.5 to 8 m) above the high-water line, in land already made (`VoxelWorld.filled`; it never fills a column) and with air above (`tide_line_y`).
- On those spots go the `picks`: driftwood, green sticks, bladderwrack, kelp and sometimes a bone, as ground item stacks, and `log_chance` of a barkless green log (`bark` 0) of one of `log_species`, marked `drift`.
- Nothing is laid in a fixed climate (tests call `wash_once` directly).

## Driftwood

- `driftwood` is a fuel piece like `firewood` (`data/fire.json` pieces, kindle_out, woodpile items; it starts a woodpile).
- It comes in soaked: its wood is `green` (moisture 60, half the heat), so it barely burns until it has dried in a woodpile (the wood curing, 48 game hours), and then burns like firewood.
- The bands take it as fuel, worth a little less than firewood.

## Shell hooks and beads

- `shell_fishhook`: one from a mussel shell, snapped and ground on a sandstone slab (recipe `shell_fishhook`, surface `sandstone`).
  Tied to cordage it makes a `shell_hook_line` (recipe `shell_hook_line`), a fishing trap whose catch for every fish lies between the gorge line's and the bone hook line's (`data/animals.json` traps).
- `shell_bead`: three from a mussel shell, broken, ground into discs on a sandstone slab and bored with an awl (`stitch` tool; recipe `shell_beads`).
- `shell_bead_string`: twelve beads threaded on a cord (recipe `shell_bead_string`).
  The bands value beads and strings as a new kind of goods, `ornaments` (`data/trade.json`, wanted 1.5 times as much as their worth).
  They aren't worn: there is no neck slot (question 4958).

## Art and guide

- Voxel ground models and icons for driftwood, the shell hook and its line, beads, the string of beads and both salt pans: `tools/items/coast_art.py`, written to `assets/models/voxel_items_coast.json` (merged over `voxel_items.json` by `VoxelItems`) and `assets/textures/items/`.
- Field guide: "After a gale", "Salt pans" and "Shells" paragraphs on "The sea", and a source line for each new item.
- Tests: `tests/smoke_coast_finds.gd` (step `smoke_coast_finds`).
