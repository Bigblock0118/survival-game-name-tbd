# Nearby lookups: distance, reach and fire heat (current design)

Part of "Current design" in `CLAUDE.md`.
Written after the second code review (asked for by Block, 2026-12-18), which found that the fire, plant and animal systems each asked "what is near" in their own way.
This is how the game works right now: an early draft that may change.
Use these helpers instead of writing a new loop, so every system means the same thing by "near".

## Finding entities near a spot

- `EntityManager.near(pos, r, type)`: entities of one type whose position is within `r` metres of `pos` in 3D (a sphere), in id order.
  When few entities of the type exist at all (`EntityManager.NEAR_FEW_TYPED`, 32) it checks those directly instead of every entity in the buckets (a woodpile search beside each spot of a big grass fire read every fire around it).
  Any radius works: it looks as many 8 m buckets (`EntityManager.BUCKET`) out as `r` needs.
  Until 2026-12-18 it looked only one bucket out, so a radius past about 8 m silently missed things in some directions: wolves and foxes sensed prey at 8–16 m instead of their 25–45 m `sense_m`, scavengers and animals walking into traps or storage looked 8–16 m instead of 30 m, a guard dog covered about 8 m of its 12 m, and a large room's heat could leave out fires far from the corner it measured from.
- `EntityManager.within_xz(pos, r, types)`: entities of several types within `r` metres across the ground, at any height (maps, fire spread, smokehouses).
- `EntityManager.item_ids_in_square(corner, size)` and `ids_in_square`: everything in a square of ground, for passes that step the world cell by cell (`ActiveArea`).
- `EntityManager.typed(type)`: every entity of one type, in id order.
- `EntityManager.typed_shared(type)`: the same list, kept until an entity of that type is added, removed or changes type (`type_version`), for scans many times a frame such as the animal ones (herds, wolf packs, alarms, spawning, pens, thrown weapons; the efficiency audit, 2026-12-21: `typed` sorts and copies every one at each call, 12 µs with 60 animals and 64 µs with 300, against under 1 µs). Read it only: never change the list it returns.
  Use it only for passes that must see all of them (saving, a type's step); never to find what is near something.
- Never loop over every entity to find nearby ones (see "Keep every frame short" in `CLAUDE.md`).

## Something there already

- `PlacedThings.is_free(a, pos, r, skip)` and `taken(...)`: whether a placed thing stands within `r` of where something is about to be set down (Block, question 1651, 2026-12-21: one shared list).
  The list (`PlacedThings.types()`) is the core placed things (`PlacedThings.CORE`: fire, workpiece, woodpile, vessel, rack, mortar, storage, trap, beehive, light) and every registered system's type, unless its hooks say `"spot": false` (rope ladders, bridges and hoists hang from edges, posts and beams).
  Each set-down keeps its own radius (0.3 m for a light up to 1.2 m for a sluice); before, each also kept its own list of types, so a mill was blocked by a beehive and a mortar wasn't.
  A woodpile or fire laid by another one adds to it first, a workpiece keeps its own gap (it is set on looms and slabs on purpose) and traps keep their own rules (on a log, in water, over a pit).

## A fire nearby

All in `Fires`; each caller passes the stage set it means:

| Stage set | Stages | Used for |
| --- | --- | --- |
| `Fires.LIT` | tinder, kindling, fuel, embers | anything glowing: animals and wolves keep away, the progress hints |
| `Fires.WORKING` | kindling, fuel, embers | a fire to work beside: resin and glue steps (`work_fire_m`), smoking |
| `Fires.FLAMING` | kindling, fuel | open flames: drying unfired clay fast |
| `Fires.BURNING` | tinder, kindling, fuel | flames under a pot: boiling, melting fat, wild fire spread |

- `Fires.fire_near(em, pos, r, stages)`: the first such fire (lowest id) within `r`, or `{}`.
- `Fires.fires_near(em, pos, r, stages)`: all of them, in id order.
- `Fires.warmth_near(em, pos)`: degrees C the warmest fire adds to the air at `pos`, through `Fires.warmth_at` (full heat within `full_radius_m`, falling to 0 at `radius_m`, measured across the ground, nothing more than 3 m above or below).
  Player warmth (`Fires.warmth_for`), drying racks, clothes racks and spoilage all use it, so "warm enough to dry" and "warm enough to feel" always agree.
- `Fires.light_within(em, pos, r)`: whether any fire within `r` gives light (`light_m` above 0): what raiders and predators fear.
- `Fires.burning_light_near(em, pos)`: whether a fire's light reaches `pos`, for the eye adaptation only.
- Older checks of one fire's own stage (`stage in Fires.BURNING or stage == "embers"` in furnaces, views and remote players) mean `Fires.LIT`; new code writes `Fires.LIT.has(stage)`.
- Wild fire spread has its own candidate search (`FireSpread.candidates`): what catches is more than "a fire nearby".
- Rooms (`Shelters`, `Smokehouses`) count only fires inside the room's interior blocks, after the lookup.

## Reach

- A player reaches what is within `ToolDefs.reach_m()` (3.5 m, `reach_m` in `data/survival.json` "equipment") of their eye, plus 0.75 m of slack for the aimed point: `GameAuthority._in_reach(pid, point)`.
  Every `request_*` that acts on a spot or an entity checks it (on the host in co-op), not the client.
- Placed storage opens from the same `ToolDefs.reach_m()`, measured from the player's position (`Storage.open_entity`, the woodpile panel); thrown and shot weapons use `Hunting.reach_m(tool)`.
- A new interaction checks `_in_reach` with the point actually aimed at (`GameAuthority.micro_center` for a cell, the block centre for a block, the entity's position or its closest point).

## Players near a spot

- Systems that ask whether any player is close (animal despawn, raiders, scavengers) loop over `a.players` and compare distances; there are at most four players, so no index is needed.
