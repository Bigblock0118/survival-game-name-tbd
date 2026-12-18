# Mining and crushing (2026-12-18)

Asked for by Block (2026-12-18), on branch `claude/project-thread-rro2xr`, built on his recorded answers (questions 12, 280, 288, 289) and three new ones (questions 600 to 602, all answered on cards).

What the player sees:
- An antler pick (from a red deer antler) digs soil and breaks soft rock (shale, sandstone, copper ore, limestone) quickly, but not sound granite or chert.
- A grooved stone maul (a hammerstone pecked with a groove, 3 withies) breaks any rock faster than a hammerstone and crushes ore.
- Fire-setting: a fire kept burning against a rock face cracks it as it dies down; water thrown on the hot rock cracks it deeper; cracked rock is softer, so an antler pick can work hard rock once it's cracked enough.
- Mine roofs: dig wider than the rock spans and the roof creaks and drops grit, then falls in as rubble a few game minutes later; a level beam run under the roof, resting on posts or the rock walls, holds it.
- Crushing: copper ore laid on a stone is crushed with the maul and picked over: 4 ore give 3 crushed ore and 1 picked ore (for smelting in M9).
- Crushed ore washes into malachite grains in the panning dish in any water, or in the plank sluice, which is back now.
- Voxel icons and box models for the five new items; a field guide page "Mining and crushing ore" with two pictures.

How it works: see `docs/design/mining.md`.
No save version change: the new state is new keys in the authority's `work` and a new entity type.

Tested: `tests/smoke_mining.gd` (step `smoke_mining`, 69 checks), the full smoke test (its 5 data-validation failures fixed and those steps re-run, 0 failed) and the boot test.

Left: caves (world generation phase 3), soil roofs (question 603), taking a frame down (question 604), what smelts (question 605, M9).
- Block's answers to questions 603 and 604 (2026-12-18): natural dirt, grass and clay roofs span about half a metre and fall as loose dirt after the warning; taking a beam frame down (or one falling) checks the roof it held.
