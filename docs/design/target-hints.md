# Target box and right-click hints

The box under the crosshair says what you are looking at and what each key would do there.
Each line is `[key, text, possible]`; an impossible one says what is missing.
It used to be one 370-line function in `main.gd` (`_target_info`) with a 150-line `_rmb_action` beside it, and every new system added lines to both, so parallel branches collided there.
Block asked for the split on 2026-12-21 (bug-check ranking): same strings, same order, one small file per system.

## Where things are

- `scripts/ui/target_hints/` holds all of it; `main.gd` only points a `HintCtx` at the current look and calls `TargetHints.info`.
- `HintCtx` is what a helper reads: the authority, entities, world, clock, the local player's id and position, whether the player has chosen to fit dry stone, the tool in hand, and `likely_craft` (cached).
  Helpers only read; every change still goes through `GameAuthority.request_*`.
- `HintBox` is what a target's helper fills in: `title`, `info`, `acts`.
  A helper that has the whole answer at once (the knapping, weaving and coiling boxes) sets `early` instead.
- `TargetHints.info(c)` handles "nothing aimed at" and water, then hands an entity to the helper for its type (one `match` line each) or the ground to `VoxelHints.fill`.
  After that it adds the "Hold E" take-up line and the right-click line.
- `RmbHints.action(c, t)` is the right-click line.
  It asks each system's `rmb...` function in a fixed order, and the first that answers wins (the order is the order the checks always had: more specific first).
  A `rmb...` function returns `null` for "not mine, ask the next one", or an Array (even an empty one) as the answer.

## Craft keys

A row with a fourth element (`CraftKeys`) works a piece and is drawn in the [craft key strip](craft-key-strip.md) instead of the box.

## Helpers, one per system

| File | Target lines | Right-click lines |
| --- | --- | --- |
| `tree_hints.gd` | trees, logs, stumps, bark | |
| `plant_hints.gd` | wild plants, crops | |
| `workpiece_hints.gd` | workpieces on the ground | laying a stack down to craft |
| `fire_hints.gd` | fires | what goes on a fire, laying tinder |
| `item_hints.gd` | things on the ground | eating, remedies, placing |
| `woodpile_hints.gd` | woodpiles, charcoal mounds | stacking wood, earth, lighting a mound |
| `storage_hints.gd` | placed storage | putting in, lining a pit, setting down |
| `rack_hints.gd` | drying racks, hung cords | hanging food, hanging a cord, setting up |
| `mortar_hints.gd` | mortars | filling, setting down |
| `vessel_hints.gd` | tubs | tubs, water containers |
| `sluice_hints.gd` | sluices | panning, feeding a sluice, setting one |
| `mill_hints.gd` | waterwheel mills and windmills | pouring grain in, setting a mill down |
| `power_hints.gd` | shafts, gear boxes, pulleys, powered machines | laying a piece, carrying a run on, belting pulleys, filling a machine |
| `bee_hints.gd` | beehives | |
| `animal_hints.gd` | animals, traps, carcasses | |
| `light_hints.gd` | torches and lamps on the ground | lighting, filling, setting down |
| `liquid_hints.gd` | | weirs, water paint, scraping, tinting, melting fat |
| `voxel_hints.gd` | the ground, beds, tilled soil | dry stone, quenching hot rock |
| `row_hints.gd` | | sealing a leak, hollowing a log, mending clothes, lashing a log, warping a loom (each only when `RmbTable` gives it the click) |

## Loose stock in the live target box

`InteractionHints.with_context` names the single portion Q sets down for sticks, raw timber, kindling, birch bark, nettle stalks, raw clay, storage baskets and firewood.
At a workpiece or storage box the Q line says it sets the portion down in front of the player.
The targeted action keeps its own line, and a crowded drop still shows the authority's ground-spot refusal.

## Eating, and a click that picks up

With food or a working remedy in hand the box ends with a "Hold RMB" line, whatever a tap would do there (`ItemHints.eat_row`, added in `TargetHints.info`; Block, 2026-12-28), and `RmbHints` gives the tap's own line: laying it down to craft with, putting it in or on.
At a thing lying on the ground the "RMB" line is the one that picks it up, so what else a right click could do there reads "Shift+RMB"; when the held item works on that thing, its line is "RMB" and picking up is "E" (`RightClick.works_on`).

## Adding a hint

- A new kind of entity: write `fill(c, e, b)` in the system's own helper (a new file for a new system) and add one `match` line in `TargetHints._entity`.
  A system in the registry (`Systems`, `docs/design/system-registry.md`) names it as its `hint` hook instead, and `TargetHints._entity`'s `_` branch asks the registry.
- A new right-click line: write an `rmb...` function in the system's helper and add one call in `RmbHints.action` where it should be tried.
  A registered system names it as its `rmb_hint` hook instead; the registry tries them in `Systems._list()` order, where the mills', power and press lines used to be.
- Numbers with units go through `Units`, as everywhere.
- Don't add hint code to `main.gd`.

## Test

`tests/smoke_target_hints.gd` looks at 58 targets (water, ground in several materials, beds, tilled soil, and every entity type in a few states) with up to 44 different things held, and compares a hash of each answer with `tests/golden/target_hints.txt` (1,748 looks).
The golden file was written from the old `main.gd` code before the split, and the new code matched every look.
When a hint changes on purpose, write the file again (`-- --only=smoke_target_hints --write-target-hints-golden`) and look at what changed; `--dump-target-hints=/tmp/now.txt` writes every answer in full, to diff one run against another.
The step starts from the same state whichever steps ran before it (it must pass alone and in its shard): it pins the meters, the clock, entity ids, the wild bee range and, since 2026-12-22, the player's remembered craft choices (`CraftChoices.LAST_KEY`), which the "(likely: ...)" guess on the right-click line follows.
Add a target to `_targets` when you add a hint for something it doesn't cover yet.

## The place preview's line

A building piece or roof covering in hand answers the right-click line from the place preview before any other helper (`RmbHints.action` asks `HintCtx.ghost` first; the building review, Block, question 2100, 2026-12-22): "Place the wattle panel, flush, running east to west" when it can go, or the reason it can't, greyed.
`Main._target_info` passes `Player.place_ghost()` to `HintCtx.look`; with no preview (the golden looks, or anything that isn't a building piece) the line is worked out as before.
Whatever answers, the right-click line ends with what C is set to for the held item, such as "(C: flush)", "(C: rafter 1:1)", "(C: level beam)", "(C: 1:1 pitch)", "(C: fitted)" or the paint mark (Block, question 2104, 2026-12-22).
`Main._target_info` passes `Player.c_settings()` to `HintCtx.look`, and `RmbHints.action` adds it through `CKeyHints.add_to`; `CKeyHints.text` follows the order of `Player._cycle_pitch`, so a new meaning of C goes in both.
With a light in the off hand C is for the main hand's item when C sets something for it (`CKeyHints.sets`), and otherwise puts the light out.
See `docs/design/walls-and-openings.md`.
- Key badges: helpers name the mouse buttons "LMB" and "RMB" ("Hold LMB", "Shift+RMB"), and the HUD spells them out when it draws the badge (`UiStyle.key_words`: "Hold left click", "Right-click"; Block, question 2704, 2026-12-23), so the golden file and the checks that compare badges keep the short names.
- Build readouts (the building review's round 2, Block's question 95101, 2026-12-27; first draft): a placed beam or rafter's target box says its wood, its span and how much of it the span uses, "Held well", "Near its limit" (from 80% of the span) or "Over its limit" (`BuildHints.run_line`, called from `VoxelHints.fill`; read only, `Beams.why_not` still decides).
- Build aids (the building review's round 2): `BuildHints` adds a beam or rafter's span reading and, for a post, wall, beam or laid earth block, what taking it down would bring down (`BuildHints.fall_line`, from `WhatIf`, kept for each piece and world edit; `docs/design/beams-and-roofs.md`).
