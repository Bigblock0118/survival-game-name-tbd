# The bloomery and wrought iron

First draft on main (pull request 987).
Asked for by Block (2026-12-27); built to his answers to questions 98701 to 98706 (`docs/questions/q98700-bloomery.md`); plan in `docs/roadmap/bloomery.md`.

## Building it (question 98701 (a))

- `straw_clay` (recipe `straw_clay`: clay, sand and chopped straw or cut grass, makes 3) is right-clicked onto a cold, bare fire pit with open ground round it and headroom above (the kiln's checks, `Bloomery.refusal`, with what is in the pit already from `FireStations`, [fire](fire.md)).
- Each right-click lays one course of `course_clay` lumps; `courses` courses (4) raise the shaft about chest high (`COURSE_H` 0.3 m each).
- A fired `tuyere` right-clicked through its foot finishes it (`Bloomery.complete`); the Journal notes "Built a bloomery".
- The clay is wet for `dry_h` game hours after the last course (`mend_dry_h` after the tuyere or a mend) and takes no charge until dry.
- State lives on the fire entity: `e["bloomery"]` (courses, tuyere, wet_until, air, open, charge, bloom, bloom_q, t, blow, fired, baked, smelts, laid).
- While a bloomery stands, the pit takes nothing else (`Bloomery.wants` turns away crucibles, pots, kiln bricks and the rest with one line).

- A ruined bloomery's stump (an old work site, [old work sites](old-work-sites.md)) is a shaft already two courses up (`Bloomery.ruin`, state "ruin" until it is built on), with `laid` 0, so taking it down gives back no clay the player didn't lay.

## The air (question 98702 (c))

- An empty-handed right-click on the bloomery turns the tuyere's mouth: closed, half open, wide open (`Bloomery.set_air`, through `request_place` with an empty hand, so co-op forwards it; `Player._place` sends it).
- The air reaching the charcoal is the opening's share (`air_share`) times the natural draft plus the bellows' blow: `share * (draft + (1 - draft) * blow)`; blow is 1 under a pot bellows (`PotBellows.hot`), `hand_blow` under a hand bellows (`Smelting.blasting`), else 0, smoothed over `blow_tau_h`.
- The shaft's heat moves toward charcoal heat plus `draft_c + air_c * air` (`Bloomery.target_c`), faster under a blast.
- Below `air_weak` it never reaches `bloom_c` (1150 °C); above `air_strong` the charcoal burns fast (`burn_mult`, applied in `Fires.step_all` instead of the crucible's blast burn) and up to `strong_loss` of the iron goes back into slag.
- Half open with either bellows is in the good band; closed never smelts, even under a pot bellows; wide open under a pot bellows loses iron.
- The inspect line says which (`air_words`), and the bloom's quality is best at `air_best`.

## The charge and roasting (question 98703 (a))

- Iron ore is right-clicked into the top, `holds` pieces at most, once it is complete, shut and dry.
- Each piece gives `charge[item]` kg of iron: raw hematite 0.12, raw limonite 0.08, roasted 0.2 and 0.14; roasted pieces also add `q_roasted` quality.
- `OreRoasting`: iron ore right-clicked onto an open fire (not a kiln, oven or bloomery) roasts in `roast_h` hours of burning (`embers_mult` as fast on embers) into `roasted_hematite` or `roasted_limonite`; E rakes roasted pieces out, or every piece once the fire is cold.
- A piece comes down after `smelt_h` hours at bloom heat, with the front shut, the clay dry and a reducing bed of charcoal (`Smelting` `reduce_coal`).

## The bloom (question 98704 (c))

- The iron gathers in the bloom; every `bloom_kg` (0.75 kg) is one `iron_bloom` (material `wrought_iron`, condition `cast`, the charge's weighted quality).
- E breaks the front open and pulls the blooms out (tongs needed while the shaft is over `lift_c`); unsmelted ore falls out with them; the Journal notes "Pulled the first iron bloom".
- The front is daubed shut with one lump of straw-tempered clay before the next smelt.
- A bloom keeps cold; recipe `consolidate_bloom` beats it on an anvil beside a blown forge (`docs/design/forge.md`), three heats with a bronze or iron hammer, into one iron bar.
  The hammering stages of `consolidate_bloom` and `iron_anvil` carry `"tool_metals": ["bronze", "wrought_iron"]`, read by `IronGate.tool_ok` in `Workpieces.swing` (Block, question 107101, 2026-12-28).
  Recipes that start from an iron bar don't, so a world that has bars but no bronze can still forge an iron hammer.
- Iron too little for a bloom stays in the shaft for the next charge, and the inspect line says so.
- E on a cold shaft with ore in it, no bloom and an empty hearth rakes the ore back out (`Bloomery.rakes_ore`; Block, 2026-12-28): before that a fire that died early left a bloomery that could be neither emptied nor taken down.
- Hold E on a cold, empty bloomery knocks it down: before its clay was first fired (`baked`) the clay laid comes back, after that only the tuyere (no free items).
  Iron too little for a bloom comes out as lumps of the roasted ore it was smelted from (`Bloomery.scraps`, rounded down), instead of vanishing.

## Wrought iron (questions 98705 (c) and 98706 (c))

- Material `wrought_iron` in `data/materials.json`: a little harder and tougher than bronze, with a better edge; steel later.
- Iron reuses the copper items through `by_material` (iron bar, sheet, wire, nails, rivets, strap hinges, forged axe, pick, knife and hammer heads, the hafted iron axe, pick, knife and hammer, iron smith's tongs).
- Iron is worked only hot: the copper smith's cold recipes carry `"not_metals": ["wrought_iron"]` (`Crafting.metal_ok`), and the iron recipes (`forge_iron_*`, `iron_hinge_straps`) carry `"metals": ["wrought_iron"]` with every stage at a fire.
- The crucible and the shaft furnace refuse iron (`Bloomery.is_iron`): no fire melts it.
- Iron items are drawn as the copper ones recoloured along wrought iron's look ramp (`StoneLooks`); the bronze-made smith's tongs have their bronze recoloured instead (`StoneLooks.recolour_bronze`, `recolour_for`).

## The look

- `BloomeryModels`: a round, tapering voxel shaft per course, grey straw-flecked clay that bakes orange-red and soots at the mouth once fired, the tuyere pipe on its left, the front arch broken open or freshly daubed, a glow in its mouth while hot; one cached mesh per look.
- Item art from `tools/items/bloomery_art.py` (icons and ground models in `assets/models/voxel_items_bloomery.json`).

## Tests

`tests/smoke_bloomery.gd`: building, drying, the air bands, a smelt to one bloom, tongs, mending, roasting, knocking it down both ways, beating a bloom into an iron bar and forging an iron axe head.
