# Farming (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Farming (M5 leftovers, first draft; crops chosen by Block: wild plants plus wild einkorn and barley): a `till` tool action (digging sticks, the wooden hoe) right-clicked on grass or dirt tills it in strokes (harder soil, more strokes; progress in the authority's `work`) into the `tilled_soil` block, whose per-block data `plot` holds `nut` (nutrients, less each harvest), `fert`/`fert_h` (wood ash, fading) and `wet`/`wet_h` (water poured on, drying).
  Items with `sow` (seeds, ramps, grain) sow a crop: a plant entity with `crop`, `g` (growth), `g_h` and `fit_sum`, stepped by `Farming.step` in curing at the rate `Farming.suits` gives (moisture near the crop's `water`, fertility), at the season's pace (`Climate.growing_hours`; `season_mult` per species), keeping `sown_h` in step so `PlantGrowth` stages read it.
  E harvests the whole ripe stand (`Farming.harvest`), scaled by the mean fit.
  A wild patch gathered at a `seeds` stage also gives seed (`Farming.wild_seeds`).
  Flax is sown as a crop too (Block, question 1494): `flax_seed` from a wild flax patch gathered while seeding, sown on a plot as `wild_flax`, grown in about five days, harvested for fresh `flax_stalks` (to ret, then spin or twist; `docs/design/cordage.md`) and two seed back.
  Cereal ears are threshed on a threshing floor and the husked grain tossed in the wind (`threshes_into`, `winnows_into`; `docs/design/pounding.md`); grain grinds in the mortar (`grinds_into`).
  Numbers in `data/soil.json` "farming" and each species' `crop`.
  Frost below `frost_kill_c` kills a crop (`Farming.frost_kills`, never in a fixed climate); einkorn and barley have an `overwinter` block instead: sown in autumn they stop at `cap` (`wintering`) and finish over `spring_days`, ripening early the next summer (`Farming.overwinter_growth`; Block, question 205).
  A species added later names `place_salt` so earlier species keep their generated stands.
