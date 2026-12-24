# Fish ponds

Asked for by Kyle (2026-12-24: "maybe fish farms as well").
First draft on branch `claude/fish-ponds-1798120000` (draft pull request 774; built on pull requests 762 and 771).
Code: `scripts/gameplay/fish_ponds.gd` (`FishPonds`), with small hooks in `Husbandry`, `Traps`, `Animals` and `PlaceUses`.
Numbers: `data/animals.json` `fish_ponds`; open questions 4622 to 4624 (`docs/questions/q4620-fishing-chum-ponds-weirs.md`).

## Taking a fish alive

- A basket trap (`fish_trap`) or net (`fishing_net`) holding a keepable fish gives it alive when E is pressed while the player carries a vessel with at least `carry_water_l` (1 litre) of plain water (`FishPonds.take_alive`, called from `Traps.interact` before the carcass path).
- Keepable fish are the species with a live item in `husbandry.live_items` and `habitat: water`: brown trout, perch, eel, tench, roach, rudd and bream (`live_<fish>` items).
- The live item is a Husbandry live item: out of water it lives `dies_h` (3) game hours (`Husbandry.step_live_stack`), then drops as a carcass; it never struggles free.
- A wild fish taken alive thins the wild stock as a dead one does (`WildStocks.take`); a fish caught back out of a pond doesn't.

## The pond

- `FishPonds.pond_of(a, pos)` fills four ways over the top water blocks of the water at `pos`.
  The pond is closed when the fill stays under `max_cells` (900) blocks, never reaches the sea (`Sea.at`) and finds no current over `currents.still_mps` (`VoxelWorld.flow_at`).
- It returns the same shape as `Husbandry.pen_of` (closed, cells, inside, space_per), so Husbandry's kept-animal step reads it as a fish's pen.
  Results are memoised in `Engine` metadata until the world's `edit_count` changes.
- Right-clicking a live fish onto water (`FishPonds.release`, routed from `PlaceUses.route`) lets it go: kept in a closed pond, wild in open water.
- A kept fish feeds itself (`fed` stays 1), drops no manure, swims with the wild fish AI (`Husbandry.step_move` skips it) and swims off when its water stops being closed for `escape_h`.

## Spawning

- Kept fish of the species in `breeds` (tench, roach, rudd, bream, perch) spawn in their `spawn_months` (Calendar months), every `breed_days`, when a grown mate of the kind is kept there and the pond has `space_per` (6) blocks of water a fish.
- Fry are drawn at `fry.size` and grow up over `fry.grow_days` (`Husbandry.young_cfg` returns `fish_ponds.fry` for water species); they skip the land young's follow-the-mother walk.
- Trout and eels live in a pond but never spawn there.

## Taking fish out

- A basket trap or net in a pond also catches its grown kept fish: each game hour `catch_h[kind]` for each one within `catch_m` (`FishPonds.trap_roll`, from `Traps.step` when no wild fish was caught).
- Chum (pull request 771) raises a trap's wild catch; it doesn't change the pond roll.

## Art

- `tools/items/fishing_art.py` draws the live fish lying on their side (ground models in `assets/models/voxel_items_fishing.json`, icons in `assets/textures/items/live_<fish>.png`).
- The field guide page is `fish_ponds` in `data/guide.json`.
