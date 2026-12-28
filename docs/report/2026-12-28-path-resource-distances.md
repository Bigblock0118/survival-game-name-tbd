# Path resource distances from spawn (16 seeds)

Measured on `origin/main` (`257f4d117`) with [`tools/progression/path_distances.gd`](../../tools/progression/path_distances.gd), with no changes to world generation, game data, saves or art.
Distances are straight-line horizontal (XZ) metres from the spawn point; they are developer figures for pacing the road from stone to iron ([`spawn-to-bronze-path.md`](../roadmap/spawn-to-bronze-path.md)).

## Summary table (metres from spawn)

Sixteen seeds were measured: the default seed (`20261215`, `SaveSlots.DEFAULT_SEED`) plus 15 extra seeds (`1001`–`15015`).
For scale, a straight-line 10-minute run on flat ground with no obstacles or fatigue covers **4,080 m** at `Player.SPRINT` (6.8 m/s) and **2,580 m** at `Player.WALK` (4.3 m/s).

| Resource | Min (m) | Median (m) | Max (m) | Default `20261215` (m) | Over 10 min sprint (4,080 m) | Over 10 min walk (2,580 m) |
|---|---:|---:|---:|---:|---:|---:|
| Clay at surface (dry bank) | 18 | 22 | 25 | 25 | 0/16 | 0/16 |
| Bank chert nodule (chert/flint) | 20 | 27 | 58 | 26 | 0/16 | 0/16 |
| Outcrop chert nodule (or outcrop) | 44 | 50 | 53 | 50 | 0/16 | 0/16 |
| Sandstone mould slab (ford) | 144 | 180 | 256 | 256 | 0/16 | 0/16 |
| Sandstone rock exposed (`soil == 0`) | 156 | 264 | 780 | 239 | 0/16 | 0/16 |
| Sandstone rock within 6 blocks | 8 | 33 | 120 | 93 | 0/16 | 0/16 |
| Copper stream (`Panning` richness >= 0.06) | 25 | 27 | 174 | 168 | 0/16 | 0/16 |
| Copper stream (`Panning` richness >= 0.20) | 26 | 36 | 207 | 207 | 0/16 | 0/16 |
| Copper ore within 6 blocks | 16 | 47 | 128 | 92 | 0/16 | 0/16 |
| Granite moor (edge) | 1,822 | 2,916 | 4,839 | 2,381 | 2/16 | 12/16 |
| Granite moor (centre) | 1,994 | 3,079 | 4,991 | 2,546 | 4/16 | 12/16 |
| Fen (any fen lake shore) | 1,303 | 2,156 | 5,588 | 2,640 | 2/16 | 4/16 |
| Fen with bog iron bed | 1,318 | 2,175 | 5,608 | 2,655 | 2/16 | 4/16 |
| Hematite/limonite bare at surface | 115 | 306 | 513 | 185 | 0/16 | 0/16 |
| Hematite/limonite bare in slate belt | 115 | 521 | 2,268 | 533 | 0/16 | 0/16 |
| Hematite/limonite top rock under soil | 6 | 40 | 108 | 55 | 0/16 | 0/16 |
| Hematite/limonite within 6 blocks | 0 | 24 | 96 | 47 | 0/16 | 0/16 |
| Coal basin (edge) | 354 | 453 | 523 | 354 | 0/16 | 0/16 |
| Coal seam bare at surface | 418 | 616 | 961 | 557 | 0/16 | 0/16 |
| Chalk belt (`chalk > 0`) | 0 | 139 | 347 | 200 | 0/16 | 0/16 |
| Chalk/flint rock bare at surface | 36 | 226 | 398 | 279 | 0/16 | 0/16 |
| Salt spring (pool edge) | 270 | 527 | 1,249 | 541 | 0/16 | 0/16 |
| Sea shore (brine water) | 2,833 | 3,213 | 4,162 | 4,162 | 1/16 | 16/16 |
| Settlement (band camp) | 117 | 170 | 507 | 158 | 0/16 | 0/16 |

Notes on rows:

- **Copper stream thresholds:** `0.06` is the lowest non-empty panning reading in `data/metal.json` ("A few green specks among the black sand"); `0.20` is "A good trail of green grains" and the threshold where `ProspectFinds` marks `pan_copper` on a map.
- **Granite moor:** measured from `Geology.domes_near` ([`granite-moor.md`](../design/granite-moor.md)).
  Domes have radii of 140–185 m, so edge distance is 140–185 m shorter than centre distance.
- **Hematite/limonite:** `Geology.rock` places the ironstone bed across over half of all land at `IRON_FROM` (10 blocks above `col.x`), both inside and outside slate belts.
  Both the general bare-rock distance and the bare-in-slate-belt distance are shown so the two aren't confused.
- **Salt:** both inland salt springs (`SaltSprings`) and the sea shore (`Basins.sea_dist_at <= 0`, which also supplies brine via `Salt.brine_at`) are shown.
- **Settlement:** `SettlementSites` puts the first band camp in region `(0, 0)` `120–230 m` from the first old camp.
  Seed `4004` fell back to a neighbouring region (`507 m`) because region `(0, 0)` had no valid lean-to spot.

## What is often missing within a 10-minute sprint

Even on an ideal straight-line sprint (4,080 m, ignoring hills, water, hunger, thirst, stamina and detours to search), three landmarks fall past 10 minutes on at least one seed:

1. **Granite moor (tin):** past 4,080 m on **2/16 seeds** at the edge (`6006`: 4,839 m; `7007`: 4,751 m) and **4/16 seeds** at the centre (adding `14014`: 4,166 m; `15015`: 4,204 m).
   At walking pace (2,580 m), **12/16 seeds** put the moor beyond 10 minutes.
   Every other bronze prerequisite (clay, chert, sandstone mould slabs, copper stream, copper ore, coal basin) sits within 560 m on all 16 seeds.
2. **Fen with bog iron:** past 4,080 m on **2/16 seeds** (`4004`: 4,221 m; `6006`: 5,608 m), and past walking pace on **4/16 seeds**.
   Because `Fens.of_basin` keeps fens outside the first 1,024 m map, bog iron is always a multi-kilometre trip—though bedrock hematite/limonite is far closer (bare at surface: 115–513 m; under soil: 6–108 m).
3. **Sea shore (brine):** past 4,080 m on **1/16 seeds**, which happens to be the default seed `20261215` (4,162 m), and past walking pace on **16/16 seeds**.
   For salt specifically, inland salt springs are much closer (270–1,249 m; 541 m on `20261215`).

Everything from Stone Age basics through copper, charcoal, coal, chalk, salt springs, settlements and bedrock iron ore lies within 1.25 km on every measured seed.

## Methodology

- **Command:** `godot --headless --path . -s res://tools/progression/path_distances.gd -- --seeds=16`
- **Seeds:** `20261215` (default), `1001`, `2002`, `3003`, `4004`, `5005`, `6006`, `7007`, `8008`, `9009`, `10010`, `11011`, `12012`, `13013`, `14014`, `15015`.
- **Wall runtime:** `406.40 s` total (6 min 46 s; per seed `10.60 s` to `47.77 s`, depending on how far outward fens, moors and rock scans had to search).
- **No full chunk generation:** each seed runs `WorldGenerator.run(true, false)` and `build_region(Vector2i.ZERO, true)` only, populating region `(0, 0)` column data and generated entities (no chunk blocks filled, no meshing).
  - Spawn is the first grass column scanning outward rings from `WorldStart.SPAWN_HINT` `(108, 128)` (matching `WorldStart.find_spawn` without entity colliders or `StartSpot.choose`, which may shift spawn by up to 48 m if a starter need is missing).
  - On all 16 seeds, spawn landed at `(108.5, 128.5)`.
- **Search radii and grid steps:**
  - `max_r = 8,000 m`.
  - **Region `(0, 0)` exact entities:** `settlement` (`SettlementSites.sites_of`, falling back to ring-1 regions if empty), `chert_bank`, `chert_outcrop`, and `sandstone_slab_ford` (`w.generated_entities`).
  - **Clay at surface:** ring scan at `1 m` step across built region `(0, 0)` (`soil.x == CLAY` and dry), falling back to `8 m` outward if none.
  - **Granite moor:** exact via `Geology.domes_near` with expanding square reach.
  - **Coal basin:** `Geology.coal_basin_of` over squares `(-1..1, -1..1)` with `2 m` ray march for the ragged edge; bare coal seam scanned at `6 m` step across the basin box.
  - **Chalk belt:** expanding rings at `8 m` step (`16 m` past 2,000 m).
  - **Salt spring:** `SaltSprings.of_region` on rings `1..4` around the first map.
  - **Sea shore:** `Basins.is_sea` on basin rings `1..4`, with `8 m` ray march via `Basins.sea_dist_at`.
  - **Fen and bog iron:** `Fens.of_basin` sorted by lower-bound distance; each candidate fen ring sampled across 72 angles at `4 m` radial step.
  - **Copper stream:** channel centrelines sampled every `8 m` (strip river/streams in the first map, `Basins` polyline points outside), ordered by region lower-bound distance.
  - **Copper ore within 6 blocks:** fault planes (`Geology.fault_of`) sampled at `2 m` step across the fault zone, plus expanding grid at `4 m` (`8 m` past 600 m, `16 m` past 2,000 m) for sandstone–shale contact ore.
  - **Sandstone rock and hematite/limonite beds:** expanding square rings at `6 m` step (`10 m` past 600 m, `16 m` past 1,800 m, `32 m` past 4,000 m).
- **Copied private math:** `scripts/world/` was not modified.
  - Outside built region `(0, 0)`, `Sampler._compute_col()` copies the single-column surface, soil, water distance, flow and channel calculations from `WorldGenerator._column_data()` (without chunk allocation).
  - Outside built columns, `Sampler.copper_richness()` copies the upstream walk from `Panning.richness()` and `Panning._ore_near()`; inside built columns it calls `Panning.richness(world, x, z)` directly.
- **Caveats:**
  - Straight-line distances ignore terrain climbs, rivers, lakes and detours.
  - Coarse grid scans (4–32 m) can step over a single-column bare-rock pixel, so true bare-rock minimums may occasionally be slightly closer than reported.
  - `clay_surface` counts dry-bank clay only; pond-bed clay is excluded.
