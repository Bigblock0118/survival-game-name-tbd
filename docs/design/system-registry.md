# System registry: one place a placed system plugs in

Built for question 1603 (the efficiency audit; Block, 2026-12-21: "work on each of these").
The waterwheel mill changed 13 existing script files when it went in, mostly one or two dispatch lines each (the curing `match`, E, hold E, right-click, kit placing, the reach box, the target box, the right-click hint, the views).
Those shared lines are where parallel branches conflicted.

Now a system that owns a kind of placed entity describes itself once, in its own file, and `Systems` (`scripts/gameplay/systems.gd`) answers the shared dispatchers for it.

## Adding a new placed system

1. Write its helper as usual (say `Kilns` in `scripts/gameplay/kilns.gd`, with `const TYPE := "kiln"`).
2. Give it `static func system_hooks() -> Dictionary` at the end of that file (see the hooks below; `Mills.system_hooks()` is a full example).
3. Add the class to `Systems._list()`, one line, in the order its kit and right-click hint checks should be tried.
4. Add its smoke checks in its own test file, as ever, and run `smoke_systems` with them.

That is two shared lines (the `_list()` entry and the smoke step row) instead of about thirteen.
Systems needing something the hooks don't cover still add their line to the dispatcher in question, in its place; add a hook here instead when a second system needs the same.

## The hooks

`system_hooks()` returns `{"types": {TYPE: {...per-type hooks...}}, ...system hooks...}`.
Callables are static functions (`aabb_of`, `MillHints.fill`); write a small `_use_on` wrapper when a function's arguments differ.

Per entity type:

- `aabb` `(e) -> AABB`: the reach and aiming box (`EntityManager.aabb_of`).
- `interact` `(a, pid, id, e) -> Dictionary`: E (`Interactions.route`).
- `take_up` `true`: hold E repeats `interact` until the thing is gone (`TakeUp`).
- `take_up_if` `(e) -> bool`: with `take_up`, hold E picks it up only while this is true (`Systems.take_up_ok`, read by `TakeUp.holds` on the client too; pot bellows: only with no fire burning in front).
- `hold_e` `(a, pid, id, e) -> Dictionary`: one beat of holding E on it, sent again every beat while E is held (`GameAuthority.request_hold_e`, `Systems.holds_e`, `Player._step_e_pump`; pot bellows pumped). Checked after `TakeUp.holds`, so a thing can be pumped while it works and taken up when it doesn't.
- `take_step` `(a, pid, id, e) -> Dictionary`: what each step of hold E does instead of `interact`, for a type whose E does something else (a clutch's E throws its lever, hold E picks it up; `DriveTrain.take`).
- `takes` `true`: items right-clicked onto it are sent to the authority and never eaten (`RightClick`).
- `use_on` `(a, pid, id, e, addr, st, target) -> Dictionary`: a held item right-clicked onto it (`PlaceUses.route`).
- `step` `(a, id, e, hours) -> bool`: its curing pass step; true when it changed (`Gathering.cure_entity`).
- `work_seconds` `(a, pid, e) -> float` and `work` `(a, pid, id, e, tool_id, q) -> Dictionary`: holding the left mouse button on it (`GameAuthority.swing_seconds`, `_swing_entity`; the press's crank).
- `hint` `(c, e, b)`: fills the box under the crosshair (`TargetHints`).
- `mesh` `(ev, e, root, mi, mat) -> Material`: builds its look (`EntityViews._spawn_node`), like the other mesh builders.
- `restyle` `(ev, e) -> bool`: a changed entity whose node can stay (only a speed or facing changed).
- `redraw` `true`: drawn again when it changes and `restyle` didn't take it.

Per system:

- `place_item` `[is_kit(item) -> bool, set_down(a, pid, addr, target) -> Dictionary]`: setting its kit down (`PlaceUses.route`, `RightClick.sends`).
- `plan_item` `(a, pid, item, target) -> {"why", "e", "turn"}`: where its kit would stand if set down there, or why it can't, changing nothing; its own `set_down` starts from it (`Systems.plan_item`, `plans`; machines put up piece by piece, `BuildSites.spot`).
- `place_on` `[wants(a, item, target) -> bool, use(a, pid, addr, target) -> Dictionary]`: its own use for an item that isn't its kit, right-clicked at a target (a rope onto a post or tree ties a rope bridge), checked just after the kits (`PlaceUses.route`, `RightClick.sends`; `Systems.wants_place_on`, `place_on`).
- `colliders` `(entities, pos, out)`: adds its solid boxes near `pos` to `out` for the mover, after trunks and stumps (`EntityManager.colliders_near`, `Systems.add_colliders`; a rope bridge's slats and hand ropes); read only, so every client runs it for its own player.
- `rmb_hint` `(c, t, st, item, name) -> Variant`: its right-click line, null when not its own (`RmbHints.action`).
- `rmb_set_down` `(c, t, st, item, name) -> Variant`: its right-click line for setting its own things down, asked late, after the lines for things already placed, so a crushing stone held at a woodpile still says only wood goes there (`RmbHints.action`, `Systems.rmb_set_down_hint`; question 1650).
- `clear_grass` `true`: its kit needs tall grass pulled or cut first where it goes (`TallGrass.placing_blocked`, `Systems.kit_needs_clear_ground`; Kyle, 2026-12-20).
- `spot` `false` (per type): it takes no spot on the ground, so it isn't "something there already" when another thing is set down (`PlacedThings`; rope ladders, bridges and hoists). Every other registered type is, and its own set-down asks `PlacedThings.is_free` with its radius (question 1651; `docs/design/near-checks.md`).
- `views` `[ViewScript]`: view helpers `EntityViews` keeps one of each (`EntityViews.system_view(script)`), with `process(delta, entities, cam_pos, has_cam)`, `is_empty()`, `forget(id)`, `clear()` and a static `prewarm()`.

## Why behaviour stays the same

Each dispatcher asks the registry where the moved lines used to be (or, for a `match` on the entity type, in its `_` branch), and every registered type is its system's own, so no other check meets it earlier or later than before.
Kit checks and right-click hints run in `_list()` order at the place the sluice's lines were, the sluice first.
The crushing stone's and the compost bin's kits, and ears spread on a threshing floor, used to be tried earlier in `PlaceUses.route`; `smoke_systems` checks that no item they take is wanted by any check now tried before them, so every right-click still goes where it did (question 1650).
The tables are built once and kept in `Engine` metadata (static vars on a `class_name` script can be re-initialised).
A type no system registered costs one dictionary lookup in the `_` branches.

`tests/smoke_systems.gd` checks every registered type has its hooks, is no longer named in the shared lists, and goes through E, hold E, right-click, the crank, the reach box and the views as before; the systems' own steps (`smoke_mills`, `smoke_power`, `smoke_juicing`) and the target box golden (`smoke_target_hints`) pass unchanged.

## Registered so far

- `Sluices` (`sluice`), `Pounding` (`pounding`: threshing floors, crushing stones, querns), `Compost` (`compost`): moved in next (Block, question 1650, 2026-12-21), their lines in ten shared files replaced by the registry's; the sluice's right-click lines (panning too) keep their place by coming first in `_list()`.
  The compost bin has no target box lines of its own (it never had), so it is the one registered type without a `hint`.
- `Mills` (`mill`), `DriveTrain` (`drive`), `Machines` (`machine`), `JuicePress` (`juice_press`): the four newest placed systems, which caused the most conflicts.
- `RopeLadders` (`rope_ladder`, Block, question 1560): the first system written for the registry from the start; it sets only the hooks it needs (no `takes` or `redraw`), so `smoke_systems` checks those two flags only on the four systems moved in.
- `RopeBridges` (`rope_bridge`, Block, question 1560): the first to use `place_on` (rope onto a post or tree) and `colliders` (its deck and hand ropes are walked on).
- `Hoists` (`hoist`, Block, question 1740): hauled by holding the left button (`work_seconds`, `work`), and its hook moves without a redraw (`restyle`).
- `PotBellows` (`pot_bellows`; Block, questions 3970 to 3972): the first to use `hold_e` (pumped while E is held) and `take_up_if` (picked up only with no fire in front).
- `TrailMarkers` (`cairn`, `marker_stick`; Block, 2026-12-22): its `place_on` sets a marker where C chose to mark the trail and cuts a blaze into a tree with a blade; its `use_on` builds a cairn up and ties a stick.
- `Seines` (`seine`; Kyle, 2026-12-24): the beach seine, whose held ends follow their players from the authority's tick (`Seines.step_all`); `spot: false`, since it lies in water.
- `Settlements` (`person`; Block, 2026-12-23): the bands' people, not a placed thing but an entity type drawn and aimed at through the registry; its `views` hook (`PeopleViews`) moves them by the clock, and `spot: false` keeps them out of the set-down check.
- `ShellfishFarms` (no types; Kyle, 2026-12-24, question 93716): its `place_on` drives a stake into the shallow sea bed as a mussel pole or lays four oyster shells as an oyster bed, both plant stands (`docs/design/sea-life.md`); its `rmb_hint` says which, or why not.
- `Remains` (`remains`; Block, question 95501, 2026-12-27): a dead player's body with their gear heaped beside it; E takes the next stack and `take_up` makes hold E take all that fits, its `step` spoils the heap and lets the gear go loose after `remains_fade_days`.
- `Chutes` (`chute`; Block, questions 100801 to 100804, 2026-12-28): hoppers, chutes and the sorting gate; its `step` moves batches between machines, mills, storage and hoppers, and its `use_on` fills a hopper, sets a gate or drops things down a chute.
- `Treadwheels` (`tread`; Block, question 100805 (a), 2026-12-28): the treadwheel, a power source of the drive networks; its `interact` steps the player in or out and its `step` keeps the power it gives current. The new drive pieces (crown gear, upright shaft, flywheel, full-bin trip) stay `DriveTrain`'s, which now has a `step` (`DriveParts.step`) for the trip and the flywheel.
- `Grindstones` (`grindstone`; Block, questions 101906 and 101917, 2026-12-28): the treadle and powered grindstones; its `interact` only says how it is used (holding right click grinds, `request_grind`, from `player.gd`'s hold loop like the great wheel), a `step` that lets the drawn stone run down, and the powered one is a consumer of the drive networks (`DriveTrain.NODE_TYPES`, `Grindstones.ports` and `demand`).
- `TinTroughs` (`tin_trough`; Block, 2026-12-28): the old tin camp's washing trough, placed only by the generator; its `use_on`, `step` and catch hand over to `Sluices` once it is mended, and it has no `take_up`.
- Not yet: the core placed things (fire, woodpile, storage, rack, mortar, vessel, trap, beehive, light), whose lines carry more special cases; each moves in when a branch next changes it (Block, question 1650).
- Still named outside the registry: `TallGrass.CLEARS` (types that keep grass from growing back under them) and the lightning targets.
  What blocks a set-down is one shared list since question 1651 (`PlacedThings`).
