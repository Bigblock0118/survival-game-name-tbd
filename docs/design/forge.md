# The smith's forge, anvils and fans

Iron Age step 2 (asked for by Block, 2026-12-27; questions 99801 to 99807 in `docs/questions/q99800-iron-forge.md`; plan in `docs/roadmap/iron-forge.md`).
Numbers are in `data/metal.json` ("forge", "iron_heat") and `data/survival.json` (`machines` "fan").

## The forge hearth (`Forge`, `ForgeModels`)

- Built on a cold fire pit (not burning, not embers, nothing on it), like the bloomery: right-click whole stone blocks (`stone_block`) or fired brick blocks (`brick_block`) onto it, one block a course, three courses (Block, question 99801 (b): a raised, waist-high hearth worked standing).
  The first block sets the hearth's material; the other kind is refused.
- Then a fired tuyere (`tuyere`) through its side, then the hood and chimney (two more blocks of the same kind at once).
  Done when all three are in (`Forge.complete`).
  The pit needs headroom (`clear_h`) and no kiln, oven, bloomery or other placed thing on it (`PlacedThings.is_free`).
- State on the fire entity: `"forge": {"courses", "mat", "laid": [items], "tuyere", "hood", "fired"}`; the fire itself burns as before.
  While a forge is built, crucibles, pottery, roasting ore and other furnace parts are refused on it.
- Drawn round the pit from voxel cells (`ForgeModels`, shared looks keyed by `look_key`), sooty once it has burned (`fired`), the coals glowing white while its kept heat is over 1100 °C (`Forge.hot`).
  Its box (`Forge.aabb`) grows with the courses and stands to the chimney top once the hood is up.
- Hold E takes it down: every block laid and the tuyere come back (`Forge.take_down`), nothing more.

## Blown and its heat

- A forge is blown while it is complete, burning and blasting (`Forge.blown`: `Smelting.blasting`, from any blower at its tuyere: hand bellows, pot bellows, mill bellows or a fan).
- Its heat is the fire's (`FireHeat.temp_c`, `Smelting.target_c`): charcoal 1150 °C plus the blast 220 °C; pot bellows and fans add their own (`PotBellows.hot_c`, the iron fan's `iron_c`).
- `Forge.blown_near(a, pos)` gives the hottest blown forge within `work_m` of a spot.

## Iron needs a blown forge (question 99802 (a))

- An iron workpiece's hot stages (`"fire": true`) are refused unless a blown forge is within `work_m` (`IronHeat.refusal`); copper and bronze still forge beside a plain fire.
- The iron recipes ask for an anvil (`surfaces`: `stone_anvil` 1.0, `iron_anvil` 1.1); bare stone ground no longer takes iron.
  Copper and bronze recipes keep stone ground and also take either anvil.

## Anvils (`Anvils`, `AnvilHints`; question 99803 (a))

- A placed system (entity type `anvil`, in `Systems._list()`): the stone anvil (`stone_anvil`, pecked from a granite or basalt cobble and ground with sand) and the iron anvil on its stump (`iron_anvil`, forged from blooms beside a blown forge and set in a sawn stump).
- Right-click one onto the top of the ground; right-click work onto it to lay it on its face (`use_on` → `Workpieces.place`, its surface from `Anvils.spot`); hold E picks it up, unless work lies on it.
- On the iron anvil a hammering stage counts `iron_anvil_blows` more hits a blow (`Anvils.extra_blows`), and its surface quality is 1.1.

## The piece's heat (`IronHeat`, `IronGlow`; question 99804 (a))

- Only for a wrought iron workpiece at a hot stage.
- A heating stage's turn (its tool ""), or an empty hand on a hammering stage (back into the fire, no progress), brings it `share` of the way to the forge's heat; a turn that leaves it over `burn_c` burns it.
- Each hammer blow takes `blow_c` off, and it cools toward the air over `cool_tau_h` game hours; a blow below `work_c` adds a cold flaw.
- The finished piece loses `flaw_q` quality a cold flaw and `burn_q` a burn (`IronHeat.after_finish`).
- Kept on the workpiece: `heat`, `heat_at`, `cold_flaws`, `burnt` (the workpiece's own `flaws` is the knapping list).
- The target box names its glow and heat (`IronHeat.describe`, through `Units.temp`); the piece is drawn glowing in five steps from dull red to yellow-white (`IronGlow`, one shared additive material a step), from its heat when last touched so clients draw it too.

## Fans (`Machines`, kind `fan`; question 99805 (b))

- The wooden fan (`fan_blower`: a snail-shaped plank case on a trestle, leather, stakes and a fireclay spout) and the iron fan (`iron_fan`, asked for by Block, 2026-12-27: a snail-shaped iron case forged at the anvil, a gear case and long crank, a three-legged stand, drawn after old smith's hand blowers) are machines of kind `fan`, set with their spout to a fire like the mill bellows.
- Belted to a mill shaft (`min_w` to `max_w`), while a fire burns in front of it, a fan keeps it blasting `keep_h` ahead and as hot as pot bellows (`hot_until`).
- Hold E cranks it by hand (`Machines.crank`, the `hold_e` hook), each turn keeping it `hand_keep_h` ahead; a fan with a fire burning in front of it isn't picked up by hold E (`take_up_if`).
- The iron fan also sets `fan_until`, and `Smelting.target_c` adds `iron_c` while it blows (`Machines.iron_fan_blowing`).

## The trip hammer on iron (question 99807 (a))

- The trip hammer takes iron (an iron bloom or bar) only while a blown forge is within `trip_m` (`Machines.add`), and stalls on an iron load when none is (`Machines.step`).
- It beats blooms with no bronze or iron hammer asked for, put in by hand or fed by a chute (Block, question 107102, 2026-12-28).
- It beats an iron bloom into an iron bar (`iron_bloom` `draws_into` `copper_bar`) and a bar into sheet as for copper, the iron drawn hot (`annealed`).

## The rest of the iron tools and fittings

Block picked "Full set, forged from bars" on a card (2026-12-28); plan in `docs/roadmap/iron-forge.md`.

- One iron bar on an anvil forges a chisel blank, an adze blade, a hoe blade, a sickle blade or a spade shoe, or two brackets (`forge_iron_*`); one iron sheet makes the saw (`iron_saw`) or a set of strap fittings (`forge_iron_straps`).
- The chisel, adze, hoe, sickle and saw are the copper and bronze items with their part in wrought iron, named by `by_material` in `data/items.json`, and are finished and hafted by the same recipes.
  Their icons and models are recoloured along iron's ramp (`StoneLooks`); the bronze-made sickle and saw keep their wooden handles and cord.
  The iron hoe tills better than the copper one.
- The iron sickle and saw are kept keen on a whetstone, like bronze (`metal.json` "whetting").
- The iron-shod spade (`iron_shod_spade`) is the shoe laid on the ground or an anvil, a carried wooden spade pared to take it, and four nails, no forge needed; it loosens, scoops and cuts sod harder than bare wood, lasts far longer, and leaves its shoe when it breaks.
- Brackets brace a level beam (`BeamBrackets`, `docs/design/beams-and-roofs.md`).
- Strap fittings give a plank door or shutter a better bonus, "Iron-banded", higher with iron strap hinges too (`alt` on the lashing stage).

