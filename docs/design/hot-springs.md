# Hot springs and steaming ground (current design)

Asked for by Block (2026-12-27, the third of six additions from the missing blocks and terrain report).
First draft on branch `claude/hot-springs` (pull request 983), built to Block's answers to questions 98301 (a) and 98302 (a) and the recommended answers of the rest (`docs/questions/q98300-hot-springs.md`).
When a branch changes this system, it updates this file in the same pull request.

## Where (world generation, `HotSprings`)

- `HotSprings` (`scripts/world/hot_springs.gd`) lays out one group for every volcanic field (`Geology.vent_of`), from the seed and the region alone, on the main thread, cached on the generator (`WorldGenerator._net_hot`, cleared with the rest of the network), like `SaltSprings`.
  A group is a `PackedFloat32Array`: pool x, z, radius, water level, water degrees, then x, z, radius and ground height for each vent.
- The pool lies on the field's flank, `POOL_DEPTH` (0.12 to 0.38) of the way in from its edge to its vent, so the soil is whole and the rise is under a metre there.
  It is the first of `ATTEMPTS` hashed spots that is level enough, off bare rock and outcrops, clear of mountains and `CHANNEL_CLEAR` from any river, stream or lake.
  Pool and vents keep `Basins.SEA_COAST` (160 m) from the sea's shore (Kyle, 2026-12-28: one stood on a pillar out at sea).
  About three fields in four get a group; every volcanic field in the first map did on the eight seeds tried.
- The pool is 2.8 to 4.2 m in radius and 38 to 42 degrees all year.
  `WorldGenerator._ponds_of` adds it as a pond, so the generator carves it like any other (3 m deep in the middle) and other ponds keep clear of it.
- Two to four vents lie on the flank (`VENT_DEPTH`, 0.2 to 0.5), at least `VENT_APART` from each other and `VENT_FROM_POOL` from the pool, each a patch of 1.5 to 2.5 m radius.
- The column fill reads the cache (`HotSprings.cached`) and lays `sinter_crust` (pale silica) out to `SINTER_M` (4 m) from the pool's edge and `sulphur_crust` over each vent patch, both with wandering edges and half-step variants (`*_half`), as the top soil over dirt.
- Each crust's edge is also frayed column by column (`HotSprings.grain`, `RAGGED_M`), and a vent patch is its round vent with lobes out to the sides (never less than the circle the burn zone uses), so neither ends in a clean line of block edges (Block, 2026-12-28, after playing test build 6).
- The sulphur texture is a muted ochre with pale mineral bloom rather than a bright yellow (Block, 2026-12-28: "looks better"); a ring of pale sinter round the patch was tried and dropped, its white squares stood out against the khaki.
  Both crusts have their own side faces, not plain dirt (Block, 2026-12-28: "block sides lacked texture"): sinter's is the dirt wall under a lip of crust with its stain running down, sulphur's is layered sulphur-stained mineral all the way down, "should not look like dirt".
  Grass, plants and trees need grass, so none grow on either.
- Generated ground blocks no longer need a slot below 64 (pull request 973).

## What the player gets

- **Soaking** (`ColdWater.water_c`, `Survival.water_warm_per_hour`, `soak_share`, `soak_heat_c`; `data/survival.json` water "hot"): the pool's own temperature stands in for the season's water temperature.
  Water over skin temperature warms the core `warm_per_c_hour` for each degree over, scaled by depth like the chill (about 4 degrees of core an hour at 40 degrees, up to normal), and keeps `air_shelter` of the cold air's chill off while you are in it.
  Out of it you are wet and chill as always.
  The soak adds to the body-heat load (`soak_heat_c`) and takes back the cooling wetness gives, so a long soak on a hot summer's day overheats you (`SummerHeat`).
- **No ice, no snow:** `Ice.thick_cm` is 0 at the pool and `Snow.lying_cm` within `WARM_M` (6 m) of its edge (`HotSprings.warm_at`); the snow view's cover map leaves those columns open (`SnowView.cover_at`) and the flow map marks the pool's water with alpha 254, which the water shader draws unfrozen (`ChunkRenderer`, `water.gdshader`).
- **No drinking or carrying** (Block, question 98303 recommended (a)): E on the pool and filling a container are refused (`PlayerSurvival.drink`, `WaterContainers.fill`), the target box says "Hot spring".
- **Vents burn** (Block, question 98301 (a)): standing on a vent patch's inner part (`BURN_SHARE`, 0.8 of its radius) costs `data/fire.json` burns `vent_per_hour` health a game hour (`HotSprings.hurt_players`, stepped with `FireBurns.hurt_players` from `Fires.step_all`), throws you back (`Knockback`), wakes you and dies as "burns".
- **Steam** (`SteamViews`, `scripts/world/steam_views.gd`, one in `WorldStart.surroundings`): a broad white cloud over each pool and a thin plume over each vent, for the nearest `max_shown` sources within `show_m` (500 m), leaning downwind; denser the colder the air (steam condenses), thin in summer.
  Its puffs fade out where they meet the ground (`proximity_fade`), and are dimmed and cooled toward night (`night_tint`) since they are drawn unlit.
  Each vent also has a mouth drawn on the ground (`SteamViews.mouth`): a seven-sided ring of crust round a dark hole, made once the ground there has loaded, so the spot the steam comes out of is marked.
  Reads `HotSprings.sources_near`, so a co-op client draws the same.
- No sulphur item (Block, question 98302 (a)); the crust breaks to loose dirt like other soil crusts.

## Art

- `sinter_crust_1`/`_2` and `sulphur_crust_1`/`_2` (`assets/textures/blocks/`, `data/textures/hot_springs.json`), drawn by `tools/ground/hot_spring_textures.py`; Block approved the previews (2026-12-27, "art is good for now"). The sulphur crust was redrawn on 2026-12-28 (crisp plates with thin cracks instead of one smooth sheet with blurry dark spots) after Block saw it in test build 6.

## Co-op and saves

- Everything is laid out from the seed on every machine; the vitals' warming is stepped on the host like the chill.
- The ground and pool change what the seed generates, so this bumps `SaveSystem.VERSION` and rewrites the generation golden file.

## Tests

`tests/smoke_hot_springs.gd` (step `smoke_hot_springs`): layout, the generated pool, ring and vents, the lookups, soaking and its limits, no drinking, vents burning, and the steam sources.
