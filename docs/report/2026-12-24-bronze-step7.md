# Bronze step 7: smith's tongs and more controlled smelting (2026-12-24)

Asked for by Block (2026-12-24: "lets work on the next immediate task"), the last two unbuilt bronze lines in `docs/roadmap/later-ages.md`: better tongs and more controlled smelting.
Questions 4410 and 4411 (`docs/questions/q4410-bronze-tongs-melt.md`), both answered by Block on cards.
Stacked on pull request 730 (bronze step 6), which carries pull request 703 (step 5).

## What was built

- **Riveted bronze smith's tongs** (question 4410 (a)): `smith_tongs`, forged hot on an anvil stone from two bronze bars and a rivet with the metal hammer (recipe `smith_tongs`, bronze only).
  Carried, they halve the blows of a hot forging stage (`SmithTongs.per_blow`); a pour wears them 0.5, against 1 for copper-jawed and 8 for wooden tongs; and a crucible holding more than 2.5 kg, the large crucible, can only be lifted by metal tongs.
  Drawn like modern blacksmith tongs, as Block asked: long reins with a rein ring, a riveted round boss and short flat-bit jaws; Block OK'd the art (`previews/bronze/smith_tongs_v2.png` in the project files).
- **Pour heat** (question 4411 (c)): a casting's quality now follows the degrees the melt stands over its melting point (`MeltControl.heat_q`): best from 100 to 250 °C over, 0.8 of it just molten, falling past 350 °C over (gassy).
  The fire's inspect line says how the molten melt reads, and the pour says when it was off.
- **Dross** (question 4411 (c)): ore smelted in the crucible (malachite grains, picked ore) leaves dross on the melt, costing a pour up to 15% of its quality; a stick right-clicked onto the fire while it is molten skims it off.

## What changed for players

- Copper poured straight off a plain charcoal fire (about 65 °C over the melt) now casts about 6% under its best; one poured with the bellows still going, far over, loses more.
  Before this, every molten pour cast the same.
- Copper smelted from ore in a crucible casts up to 15% worse unless skimmed.
- Wooden tongs can't pour from the large crucible any more.

## Tests

- New smoke step `smoke_smith_tongs` (making the tongs, a copper bar refused, fewer forging blows, the large crucible and wooden tongs, pour wear, three pours at three heats, dross from ore, skimming with a stick, native copper clean).
- `smoke_copper_path` skims its ore-smelted melt before the pour, so its check that the casting lies between the copper and the mould still holds.

## Numbers to check in play

All first draft: `data/metal.json` `smith_tongs.forge_blows`, `smelting.pour_tongs`, `smelting.pour_heat`, `smelting.dross`.
