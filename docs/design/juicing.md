# Berry juice and berry wine (`Juicing`)

Asked for by Block (2026-12-21: "add juicing, threshing and crushing"); Block chose mash, then strain (question 1495).
Threshing and crushing are their own branch and design file (`docs/design/pounding.md`).

- Raspberries and blackberries grind in the mortar into `berry_mash`, and elderberries into `elderberry_mash` (`grinds_into`, `grind_takes` 4: four handfuls make one mash).
  Mills don't take berries: their `grinds` list in `data/survival.json` "mills" names only grain, acorns and cattail roots.
- `Juicing` (`scripts/gameplay/juicing.gd`) strains mash: a mash item has `strains_into` `{"liquid", "litres", "pulp", "unsafe"}`.
  Right-clicking mash onto a set-down vessel (`request_place`, `PlaceUses` before the hot-stone food line) squeezes one mash through the best strainer the player carries into the vessel's liquid, and gives the pulp back (dropped at the feet when there's no room).
  The strainers and the share of `litres` each lets through are in `data/survival.json` "juicing" "strainers" (cloth 1.0, grass basket 0.7); with neither carried it refuses.
  It refuses a lidded vessel, one with food or stones in it, a full one and one holding another liquid.
- The juices are liquids in hydration "liquids": `berry_juice` and `elderberry_juice` (drinkable, `kcal_per_l` read by `Liquids.sip_kcal`), with `ferments_into` (`berry_wine`) and `ferment_h`.
  The stack keeps the hour the juice was pressed in `juice_h`, mixed by litres when juice is added or poured (`Liquids.AGE_KEYS`, which also holds birch sap's `sap_h`).
- `Juicing.ferment` (`ferment_all` from the authority's curing pass, after `SapTaps.ferment_all`): juice that has stood `ferment_h` in a container that doesn't leak (`Sealing.leaks`) becomes `berry_wine`, in carried containers, set-down vessels and placed storage.
  Berry wine has `sour_h` and sours into vinegar when left open (`Souring`, unchanged).
- Elderberry juice is pressed with the stack's `unsafe` flag: a sip upsets the stomach like pond water (`UnsafeWater.sip`), and boiling clears it (`UnsafeWater.on_boil`).
  `Liquids.name_of` adds "(raw: boil it)" to any non-water liquid with `unsafe`.
  Raw elderberry juice that ferments keeps the flag.
- Pulp: `berry_pulp` is a little food; `elderberry_pulp` is not food; both go in compost (`data/soil.json`).
- Looks: icons and ground models for the mash and pulp from `tools/items/juicing_art.py`; the juice is a liquid in the vessel like any other and has no look of its own.
- Hints: `VesselHints.rmb_tub` gives the squeeze line or why not; `WorldUses` gives the mash's Leads-to line.
- The juice press (asked for by Block, 2026-12-21: "a screw press style that you turn the crank on"; built after copper tools, question 1500): item and entity `juice_press` (`JuicePress`, `scripts/gameplay/juice_press.gd`), set down on top of the ground with three cells of air above, facing the player.
  Right-click mash into its basket (one kind at a time, up to `max_load`); hold the left mouse button on it with anything in hand to turn the crank (`request_swing`, `turn_s` a turn).
  Every `turns_per_mash` turns press one mash into the press's trough: its `strains_into` litres times `share` (1.3, more than a cloth), and one pulp kept in the press.
  The trough is a liquid stack on the entity (`trough`, capped at `trough_l`); the crank stops before pressing if the full output will not fit or if the liquid already there has fermented into another kind.
  Drawing the liquid off lets the existing crank progress resume, including an exactly fitting pressing.
  Right-click a container on the press to draw the juice off (`Liquids.transfer`); E takes the pulp, then the mash back, then the press once its trough is empty.
  On taking unpressed mash out, only the part that cannot fit in the inventory is dropped at the press; a second collection cannot return it again.
  Juice left in the trough ferments like juice anywhere (`JuicePress.ferment_all`, from `Juicing.ferment_all`).
  Settings in `data/survival.json` "juicing" "press"; recipe `juice_press` (two hewn beams, four planks, four stakes, two cordage; the frame and screw need a copper edge).
  Looks: `PressVoxels` builds the placed press from voxel cubes (trough and spout, slatted basket, mash, board, frame, screw, crank turned by eighths with `turns`, juice level), cached per look; icon and ground model from `tools/items/juicing_art.py`.
  Hints: `PressHints` (target box, the right-click lines for mash, containers and setting it down); crank and draw refusals use the same reasons as the authority.
- Oil seeds in the press (asked for by Block, 2026-12-21, question 1501 (c): the press also squeezes fruit and oil seeds): an item's `strains_into` may carry `takes` (how many make a pressing, 1 for mash) and `press_only` (never strained through a cloth: `Juicing.is_mash` is false, `Juicing.pressable` true).
  Three raw `beech_nuts` give 0.03 l of `beech_nut_oil` before the press multiplier, with no cake.
  Draw it into a container to fuel a lamp.
  `flax_seed` takes 3 for 0.03 l of `linseed_oil` (times the press's 1.3) and a `linseed_cake` (compost); right-clicking seed onto the press tips in a pressing's worth at a time (`JuicePress.capacity` is `max_load` pressings), and the crank turns only once the basket holds one (`JuicePress.ready`).
  Linseed oil is a liquid with `fuel_l` and no drinking, and `FoodLiquids.wants_lamp` pours any liquid with a `fuel_l` into a lamp set down, so the oil burns like rendered fat.
  Fruit (apples, cider) needs no code once fruit grows here: an item with `strains_into` goes in the press the same way.
- Linseed oil as a wood finish (`WoodFinish`, `scripts/gameplay/wood_finish.gd`; Block, question 1757 (c); wooden tools only, question 1880 (b)): numbers in `data/survival.json` hydration liquids `linseed_oil` "finish".
  A carried container holding at least `l` (0.02 l) of linseed oil, right-clicked at nothing, rubs it into the first wooden or hafted tool in the finish's `items` that isn't oiled (the off-hand first, then every other slot; `PlaceUses` before drinking).
  The tool's stack gets `oiled`: uses of protection, `share` (half) of its full durability; while it lasts each use wears it `wear_mult` (0.7) as much (`Durability.wear` calls `WoodFinish.on_wear`), and its name shows "[oiled]".
  Nothing in the game rots yet, so weir hurdles, posts, walls and roofs take no finish (Block chose tools only, question 1880).
- Seed cake (`linseed_cake`) is compost and also feed for kept goats and sheep (Block, question 1759 (b); `data/animals.json` husbandry `eats`), a rich one: `portions` gives it 0.5 of `fed` where a full portion is 0.35.
- A flax plot gives 10 seed back at an average fit (Block, question 1758 (b); `data/plants.json` wild_flax `crop` `seed_back`, scaled 0.5 to 1.5 by how well it grew): 9 press into three pressings, 0.117 l, more than a lamp's 0.1 l pour, and one sows the plot again.
- Berry paint: `berry_pulp` and `elderberry_pulp` have a `paint` block (names `crimson` and `purple`, a `water` block that fades them over 4 game days and washes them off in rain, like water paint), so a daub is a right-click at a block face (`Paint.apply`); `RightClick.eats` leaves a face-aimed pulp to paint, not to eat.
- Jam: the recipes `berry_jam` and `elderberry_jam` (steps, `fire: true`, mash plus a comb, honey or birch syrup, two jars out) make `berry_jam` and `elderberry_jam`, foods that keep 4320 hours; cooked, so elderberry jam is safe.
  Icons and ground models from `tools/items/jam_art.py`.
- Berry mead (`BerryMead`, `scripts/gameplay/berry_mead.gd`): a container of honey right-clicked onto a set-down vessel of berry or elderberry juice (`Liquids.use_on_vessel`, before the old water mead) stirs in `honey_per_l` (0.1 l a litre, `data/survival.json` "juicing" "mead") and turns the juice into the liquid `berry_must` (a juice's `honey_into`), fermenting by `juice_h` into `berry_mead` after 120 hours in a container that doesn't leak (`Juicing.ferment`), which sours into vinegar when left open (`Souring`).
  The honey-in-water mead is unchanged (`docs/design/wild-foods-and-bees.md`).
- Crab apples and wild cherries (decided by Block, question 3441 (b), 2026-12-24: drying on the rack, the press, juice then wine, and stewing), all data in `data/items.json` and hydration "liquids":
  - Dried on the rack (`dries_into`, 48 hours) into `crab_apples_dried` (rings) and `cherries_dried`, which keep 2160 hours.
  - Boiled in a pot (`boils_into`, fresh or dried) into `crab_apples_stewed` and `cherries_stewed`, so they go in one-pot stews too (`Stews.goes_in`).
  - Ground four to a mash in the mortar (`crab_apple_mash`, `cherry_mash`), strained or pressed like berry mash into `crab_apple_juice` (0.18 l a mash, leaving `apple_pomace`, a little food) or `cherry_juice` (0.12 l, leaving `cherry_pulp`, skins and stones: not food, paints dark red like berry pulp, dyes red).
  - The juices ferment by the same `Juicing.ferment` into `crab_apple_wine` (72 hours) and `cherry_wine` (48 hours), which sour into vinegar left open.
    The message on carried juice fermenting names what it became (`juicing` "fermented", a format), so it no longer says berry wine for every juice.
  - Honey stirred into either juice turns it into `crab_apple_must` or `cherry_must`, fermenting in 120 hours into `crab_apple_mead` or `cherry_mead` (`BerryMead`, `Juicing.ferment`, Block, question 4101 (a)).
  - `crab_apple_mash` and `cherry_mash` boil down beside a fire with honey, honeycomb or birch syrup into `crab_apple_jam` and `cherry_jam` (data in `data/items/fruit-preserves.json`, recipes in `data/recipes.json`, icons and ground models from `tools/items/fruit_preserves_art.py`, ground boxes in `assets/models/voxel_items_fruit_preserves.json`).
  - `PlaceUses.route` now checks Shift+right-click (`lay`) and `Workpieces.wants` before `Survival.is_food`, so Shift+right-click lays *any* food item wanted by a workpiece recipe (such as berry, crab apple or cherry mash for jam) instead of eating it.
  - `apple_pomace` is also feed for kept goats and sheep (`data/animals.json` husbandry `eats` and `portions` 0.5, Block, question 4102 (a)).
  - Tests: `tests/smoke_fruit_uses.gd` (step `smoke_fruit_uses`) and `tests/smoke_fruit_preserves.gd` (step `smoke_fruit_preserves`).
- Straining through a cloth stains that cloth, and cloth can be dipped in juice to dye it (`Dyes`, `docs/design/dyes.md`).
- Co-op: no new `request_*`; straining is a `request_place` on the vessel entity, and the press uses `request_place`, `request_swing` and `request_interact` on its entity, which syncs.
- Tests: `tests/smoke_juicing.gd` (step `smoke_juicing`).

- Meadwort (Block, question 3436) takes one meadowsweet top per vessel (`juicing.mead.tops_per_vessel`).
  Right-click the set-down, watertight vessel with the tops before fermentation ends, with the lid off.
  Honey water keeps its honey strength and start time (`brew_h`) as `meadwort`.
  Honeyed berry juice keeps its pressing clock as `flower_must` and becomes `flower_mead` through `Juicing.ferment`.
  Both keep the original food value and souring rules. A sip of finished Meadwort eases aches for three game hours (97101, 97103). The longer remaining remedy wins. Unfinished must and honey water give no relief.
