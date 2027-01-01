# The smith's forge, anvils and fans

Iron Age step 2 (asked for by Block, 2026-12-27; questions 99801 to 99807 in `docs/questions/q99800-iron-forge.md`; plan in `docs/roadmap/iron-forge.md`).
Numbers are in `data/metal.json` ("forge", "iron_heat") and `data/survival.json` (`machines` "fan").

## The forge hearth (`Forge`, `ForgeModels`)

- Built on a cold fire pit (not burning, not embers, nothing on it), like the bloomery: right-click whole stone blocks (`stone_block`, or `dark_stone_block` of basalt or slate) or fired brick blocks (`brick_block`) onto it, one block a course, three courses (Block, question 99801 (b): a raised, waist-high hearth worked standing).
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

- Iron laid in a fire comes to its working heat only in a complete forge with a blower going (`Smithing.fire_c`): in any other fire it stays `unblown_under_c` below it, so it can't be hammered.
  Once hot it may be hammered with the blower stopped: the heat is in the metal.
  Copper and bronze come to their working heat in any burning fire or embers.
- A recipe not shaped by hand yet keeps the older rule: its hot stages (`"fire": true`) are refused unless a blown forge is within `work_m` (`IronHeat.refusal`).
- The iron recipes ask for an anvil (`surfaces`: `stone_anvil` 1.0, `iron_anvil` 1.1); bare stone ground no longer takes iron.
  Copper and bronze recipes keep stone ground and also take either anvil.

## Anvils (`Anvils`, `AnvilHints`; question 99803 (a))

- A placed system (entity type `anvil`, in `Systems._list()`): the stone anvil (`stone_anvil`, pecked from a granite or basalt cobble and ground with sand) and the iron anvil on its stump (`iron_anvil`, forged from blooms beside a blown forge and set in a sawn stump).
- Right-click one onto the top of the ground; right-click work onto it to lay it on its face (`use_on` → `Workpieces.place`, its surface from `Anvils.spot`); hold E picks it up, unless work lies on it.
- On the iron anvil a move takes `iron_anvil` fewer blows (`Smithing.blows_for`); an unshaped hammering stage counts `iron_anvil_blows` more hits a blow (`Anvils.extra_blows`), and its surface quality is 1.1.

## Forging by hand (`Smithing`, `SmithShape`, `SmithModels`; Block, 2026-12-28)

Block chose "Real smithing moves" on a card after the first forge playtest: aim at the end, middle or edge to draw out, thicken, punch or bend, and watch the shape change.

- **The shape.** A piece is a row of parts along its length, each `[width, thickness]` in steps of 1, 2 or 4, with `"hole"` for a punched eye and `"loose"` for a bloom's spongy metal.
  `data/smithing.json` has each stock's shape and, under `recipes`, the shape each hot-forged recipe is worked to.
  `from` and `to` are the recipe's stages the shaping stands for; what those use is taken when the shape is right, and later stages (setting a rivet, coiling wire) are worked as before.
  `bend` 1 is a bend at the end of the goal's last part (a hoe's tang, a sickle's tip), whichever way round the piece lies; 2 is both ends (`SmithShape.bent_ends`).
  The recipes themselves are unchanged in `data/recipes/`.
- **The moves** (`SmithShape.strike`), each `blows` on the same place (the iron anvil and smith's tongs carried each take one off, never below one):

  | Held as | Struck | Move |
  | --- | --- | --- |
  | flat | the tip | draws the end out: one more part, thinner |
  | flat | the middle of a part | spreads it: twice as wide, half as thick |
  | flat | a side edge | thickens it: half as wide, twice as thick |
  | flat | a hole's middle | closes it |
  | flat, a chisel | the middle | punches a hole |
  | flat, a chisel | a side edge of the widest part | cuts a strip off, only metal the goal can spare |
  | on end (R) | the top | drives the end down: one part fewer, thicker |
  | over the edge (R) | the end | bends it down, or straightens it |

- **Nothing can be spoiled for good.** Every move but the cut has one that undoes it, and the cut never takes metal the goal needs.
  A search over every shape that can be reached found none its goal can't be reached from (all 24 recipes, 2 to 10 moves from the stock at best); `tests/smoke_smithing.gd` walks random ones.
- **The hammer.** Any metal hammer shapes metal, but a bloom (into a bar or an iron anvil) takes a bronze or iron one (Block, question 107101): the recipe's own `tool_metals` says so, and `Smithing.tool_refusal` asks before the blow and in the target box.
- **The heat is the piece's own** (`heat`, `heat_at`; numbers in `data/smithing.json` "heat" and `data/metal.json` "iron_heat").
  A right click on a fire lays metal in its coals (`Smithing.lay_in_fire`, two pieces a fire), where it comes toward the fire's heat over `fire_tau_h`; out of it, it cools over `cool_tau_h`, and each blow takes `blow_c` off (copper `copper_blow_c`).
  Copper and bronze move from `copper_work_c`.
  Iron struck between `iron_refuse_c` and `work_c` takes a cold flaw a blow and below that doesn't move; left in a fire over `burn_c` it burns.
  In the coals it takes one burn for every `fire_tau_h` hours it was hotter than `burn_c`, counted in game time, so a fast clock (everyone asleep) burns it as much as a slow one (`Smithing.burning_h`, Block, 2026-12-28).
  The finished piece loses `flaw_q` quality a flaw and `burn_q` a burn (`IronHeat.after_finish`).
- **Tongs.** A right click lifts a piece off the anvil or out of the coals into the hand (`Smithing.lift`, through `request_take_up`); over `tongs_c` it needs tongs carried, wooden ones included.
  It is carried as the item `forge_work`, whose stack keeps the whole workpiece under `"smith"` (`wp`, and `back`: the hotbar place to go back to when it is laid down), so its shape, recipe and heat survive the trip.
  Stock with nothing done to it, gone cold, is plain stock again.
  Worked metal is never a fresh bar again (Block, 2026-12-28): taken back from the list (E), a piece that was hammered, burnt or cracked is lifted as it is (`Smithing.worked`, `keeps`; the row reads "Lift it as it is"), so bad work costs quality but never the piece (question 109103), and a glowing bar is not pocketed without tongs.
  It keeps the thing it was being made into; what was put in stays in it.
- **How it is seen** (`SmithModels`): built of cubes from its shape in its metal's colour, gripped in the jaws of the tongs in the hand (yours and other players'), and let down into the coals.
- **How hot it looks** (`HotPiece`, `HeatLook`, `hot_metal.gdshader`; asked for by Block on the forging video, 2026-12-28): the metal glows at its heat now, read ten times a second, so it warms and cools smoothly as it lies there: dark, dull red, cherry, orange, yellow, near white (`HeatLook.STOPS`, one table for the metal, its light and the gauge).
  Its ends and thin edges are cooler than its middle, dark scale spreads as it cools, and over 680 °C a small light without a shadow falls on what is round it.
  All pieces share one material; the heat is an instance parameter.
- **The heat gauge** (`HeatGauge`, `Smithing.gauge`; asked for by Block, 2026-12-28): the target box shows the temperature in the colour the metal glows and a bar from cold to burning, the stretch it can be hammered in framed in gold and a white marker at its heat now.
  It shows for a piece aimed at, in the coals or on the anvil, and for a hot one carried in the tongs.
- **Aiming.** A gold outline with a dark edge (so it shows on yellow-hot metal) marks the goal, faint where the piece is right already; the aimed place is boxed in white, dim when a blow there would do nothing.
  With Options → Gameplay "Tip help" on (off by default, Block's rule for highlights and directions, 2026-12-28), the box also says the next blow and its place is boxed in blue (`Smithing.next_words`, `next_cell`).
  A look is tested against the metal itself, so the place looked at is the place struck from any side; metal in the coals, or poking into the hearth beside its anvil, is aimed at before the hearth (`EntityManager.raycast`).
  The target box sits just above the hotbar, kept short, over metal in the coals or being shaped (`Smithing.on_show`, `HUD.target_bottom`), so it never covers the piece.
  The target box says what the blow would do, how hot the piece is and why the fire won't heat it (`Smithing.would_words`, `heat_short`, `blast_line`).
- **Requests.** No new one: `request_craft_strike` (the aimed cell, `SmithShape.cell(part, zone)`), `request_craft_orient` (R), `request_place` and `request_take_up`, so co-op forwards it all already.
- **For other crafts:** `SmithModels.cell_at` turns a look ray into the aimed place, `cell_lines` and `goal_lines` draw it and the goal, and `SmithShape` is plain data in, plain data out.
- A new hot-forged recipe needs only its entry in `data/smithing.json`; `tests/smoke_smithing.gd` then makes it through the requests.

## The older heating turns (`IronHeat`, `IronGlow`; question 99804 (a))

- For an iron recipe with hot stages but no shape in `data/smithing.json`: a heating stage's turn, or an empty hand on a hammering stage, brings the piece `share` of the way to the forge's heat, and blows cool it as above.
- Kept on the workpiece: `heat`, `heat_at`, `cold_flaws`, `burnt` (the workpiece's own `flaws` is the knapping list).

## Fans (`Machines`, kind `fan`; question 99805 (b))

- The wooden fan (`fan_blower`: a snail-shaped plank case on a trestle, leather, stakes and a fireclay spout) and the iron fan (`iron_fan`, asked for by Block, 2026-12-27: a snail-shaped iron case forged at the anvil, a gear case and long crank, a three-legged stand, drawn after old smith's hand blowers) are machines of kind `fan`, set with their spout to a fire like the mill bellows.
- Belted to a mill shaft (`min_w` to `max_w`), while a fire burns in front of it, a fan keeps it blasting `keep_h` ahead and as hot as pot bellows (`hot_until`).
  Each of the two times is kept on its own (`Machines._keep_blown`), so a fan heats a fire that mill bellows blow into as well.
- Hold E cranks it by hand (`Machines.crank`, the `hold_e` hook), each turn keeping it `hand_keep_h` ahead (about 20 seconds of play, so one player can crank, lift and hammer: Block, 2026-12-28); a fan with a fire burning in front of it isn't picked up by hold E (`take_up_if`).
- Its crank and belt pulley are parts of their own that turn while it is cranked (`cranked` on the machine, until `CRANK_COAST_S` after the last turn) or belted (`DriveViews.machine_rate`; `assets/models/power_models_fans.json`, from the same cells as the item).
- The iron fan also sets `fan_until`, and `Smelting.target_c` adds `iron_c` while it blows (`Machines.iron_fan_blowing`).

## The trip hammer on iron (question 99807 (a))

- The trip hammer takes iron (an iron bloom or bar) only while a blown forge is within `trip_m` (`Machines.add`), and stalls on an iron load when none is (`Machines.step`).
- It beats blooms with no bronze or iron hammer asked for, put in by hand or fed by a chute (Block, question 107102, 2026-12-28).
- It beats an iron bloom into an iron bar (`iron_bloom` `draws_into` `copper_bar`) and a bar into sheet as for copper, the iron drawn hot (`annealed`).

## The rest of the iron tools and fittings

Block picked "Full set, forged from bars" on a card (2026-12-28); plan in `docs/roadmap/iron-forge.md`.

- One iron bar on an anvil forges a chisel blank, an adze blade, a hoe blade, a sickle blade or a spade shoe, or two brackets (`forge_iron_*`); one iron sheet makes the saw (`iron_saw`) or a set of strap fittings (`forge_iron_straps`).
  Each is worked by hand to its own shape in `data/smithing.json`; the shoe, the brackets and the straps need a chisel for their holes, and the saw's teeth and handle are worked as before.
- The chisel, adze, hoe, sickle and saw are the copper and bronze items with their part in wrought iron, named by `by_material` in `data/items.json`, and are finished and hafted by the same recipes.
  Their icons and models are recoloured along iron's ramp (`StoneLooks`); the bronze-made sickle and saw keep their wooden handles and cord.
  The iron hoe tills better than the copper one.
- The iron sickle and saw are kept keen on a whetstone, like bronze (`metal.json` "whetting").
- The iron-shod spade (`iron_shod_spade`) is the shoe laid on the ground or an anvil, a carried wooden spade pared to take it, and four nails, no forge needed; it loosens, scoops and cuts sod harder than bare wood, lasts far longer, and leaves its shoe when it breaks.
- Brackets brace a level beam (`BeamBrackets`, `docs/design/beams-and-roofs.md`).
- Strap fittings give a plank door or shutter a better bonus, "Iron-banded", higher with iron strap hinges too (`alt` on the lashing stage).

