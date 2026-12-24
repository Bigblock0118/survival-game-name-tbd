# Salt springs, brine and salting (current design)

Block chose salt on 2026-12-22 (the first copper-bridge suggestion of question 331, from the Vintage Story and TerraFirmaCraft comparison).
This is how it works now, built to Block's answers to questions 2010 (b), 2011 (a), 2012 (b), 2014 (b), 2015 (b) and 2016 (b) (`docs/questions/q2010-salt.md`).
When a branch changes this system, it updates this file in the same pull request.

## Salt springs (world generation)

- `SaltSprings` (`scripts/world/salt_springs.gd`) lays out at most one salt spring per 512 m region, from the seed and the region alone, on the main thread, cached on the generator (`WorldGenerator._net_salt`, cleared with the rest of the network).
- Brine rises where a fault breaks the bedded rock, so a spring sits on its region's fault (`Geology.fault_of`), within `ALONG` of the fault's reach along it and `ACROSS_M` off its plane.
- The spot must be level ground (`hill_mask` at most 0.35), off limestone outcrops, outside a volcanic field (`Geology.volcanic`), with at least `MIN_BEDS` metres of bedded rock under the ground, `CHANNEL_CLEAR` from any river, stream or lake, and clear of stream spring pools; the first of `ATTEMPTS` spots that fits wins.
- Springs are very rare, so one is worth a journey and a place to settle near (Block, question 2010 (b)): `CHANCE` (0.27) of regions are picked, and with the spots that don't fit about one region in four or five has one.
  The first 1024 m map has none.
  The ring of twelve regions just round it always has at least one: if none of them is picked, the first in hash order where one fits gets it (`_ring_pick`, cached under "ring"), so every world has a spring within reach.
- `WorldGenerator._ponds_of` adds the spring as a small pond (`RADIUS` 1.8 to 2.8 m, its level a block under the ground), so the generator carves its pool like any pond and other ponds keep clear of it.
- The column fill reads the cache (`SaltSprings.cached_near`, filled by `_ensure_nets` before workers run) and lays the `salt_crust` block (with `salt_crust_half` for half steps) as the top soil out to `CRUST_M` from the pool's edge, its edge wandering by `CRUST_WOBBLE`; dirt below.
  Grass plants and trees don't grow on it, since they need grass.
- The crust's block states sit among the ground blocks (51 and 52) because the generator keeps a column's top soil in a byte.
- A salt spring is not one of `VoxelWorld.springs` (fresh springs that make nearby water safe to drink).
- Nothing runs while playing: `SaltSprings.at` / `brine_at` look up the region's cached spring and measure the distance.

## Animals at the springs (salt licks)

- Grazing animals within a few hundred metres sometimes drift to a salt spring, making it a hunting spot (Block, question 2015 (b), 2026-12-23; `SaltLicks`, `scripts/gameplay/salt_licks.gd`; numbers in `data/animals.json` "salt_licks", first drafts from Grok's research note; questions 5030 to 5032).
- Red deer (250 m), roe deer (150 m), wild goats and wild sheep (300 m) take salt; each has its draw distance `draw_m`, a chance a game day `per_day`, a stay `stay_h` and a share by season (red deer hardly in winter).
- A herd's leader that is out (its active hours) and idle within its draw distance rolls once a game hour (`per_day` / 24 times the season's share) to set off; it walks there in route legs like its routes to water (`SaltLicks.leg`, worn trails pulling a little), its herd following the leader as always, wanders on the crust for `stay_h`, then goes back to its routes with no new trip for `rest_h` (a day); a trip not there after `give_up_h` is dropped.
  The trip is kept on the entity as "lick" (`x`, `z`, `r`, `since_h`, `till_h`), with "lick_roll_h" and "lick_rest_h"; no save version change, since a save without them just has no trip.
- Animals exist only near a player, so spawning helps (both ways, decided by Block, question 5030 (c), 2026-12-24) (`SaltLicks.spawn_spot`, from `Animals._spawn_species`): while a player is within a species' draw distance of a spring in season, a spawn goes to the spring with chance `lean` (0.5) times the season's share.
  When the spring is close enough to be kept (inside the despawn distance), the herd is already on its crust; otherwise it spawns on the spring's side of the player (within a quarter turn), already set off for it.
  Hill herds spawned for a spring take level ground there, though their own habitat is the hills.
- Springs are read only from the generator's cache of regions laid out so far (`SaltSprings.cached_near`), so nothing is laid out while playing; the hourly roll is a dictionary read for other species.

## Scraping the crust

- Before making a fired clay pot, hold left mouse at the crust with a sharp flake or knife (Block, question 2014).
- One successful scrape gives one existing 50 g portion of salt, costing ordinary tool wear; the first draft treats dirty scraped salt as the same usable salt item, without a separate purity system.
- The spring replenishes after 24 game hours (the first-draft `crust_regrow_h` and `crust_scrape_s` in hydration liquids brine, the latter 2 seconds at quality 50).
- `Salt.scrape` goes through `GameAuthority.request_swing` and checks the aimed crust, reach, room and swing rate; neither a refused swing nor a second player's scrape during replenishment uses the salt or wears a tool.
- The spring's region is the key in the existing saved and co-op-synced authority work map, so changing the aimed cell or leaving and coming back does not make a new supply.
- The crust stays visible; the target box tells whether it can be scraped and how long before more salt can be gathered.
- Boiling brine is the productive way to get more salt.

## Brine

- Water drawn at a salt spring's pool is the liquid `brine` (`data/survival.json` hydration liquids, `salt_g_per_l` 80): `WaterContainers.fill` calls `Salt.fill`, and the stack carries `salt_g`, the grams of salt in it.
  `salt_g` is one of `Liquids.SHARED_KEYS`, so it splits by share when brine is poured, and is forgotten when a container is emptied.
- Brine can't be drunk, from the pool (`PlayerSurvival.drink`) or from a container (`drink: false`).
  The crosshair box over the pool says "Salt spring".

## Boiling brine into salt

- A fired clay or fireclay pot of brine on a fire (`Boiling._step_fired`) boils as water does; `Salt.boil_down` takes the water down and keeps the salt.
  Once the last water is gone the salt becomes portions of `salt` in the pot's food list (`from_brine.g`, 50 g each), which E takes out (`Boiling.take`); a leftover too small for a portion is lost.
  A full 2 l clay pot gives 3 portions.
- Brine right-clicked onto a fire whose fired pot holds brine or is empty pours in to keep boiling (`Salt.wants_pour`, `pour_into_pot`, in `PlaceUses` beside sap).
- A salt pan (asked for by Kyle, 2026-12-24, question 4951; first draft on branch `claude/project-thread-e62qbz` (pull request 781)): a wide, shallow fired clay pan coiled from 4 clay (`unfired_salt_pan`, pit-fired into `salt_pan`).
  It holds 4 l, and on a fire it boils off twice as fast as a pot (the item's `boil_off_mult`, read by `Boiling.boil_off`); brine boils down in it exactly as in a pot.
  Set down on the ground full of brine (an item with `sun_dries`), out in the open, the sun dries it (`SaltPans`, run in the curing pass for pans near players): `sun_l_per_h` (0.02) litres a game hour while the air is at least `sun_from_c` (10 degrees), times the weather's drying share (`Weather.dry_share`: rain stops it, wind and summer heat speed it); nothing under a roof.
  When the last water is gone the salt is left as portions beside the pan and the pan is empty; a full pan of sea water takes about eight summer days and gives two portions.
- A bark pot or a hot-stone tub boils brine like water, so the salt is lost (question 2011 (a)); the field guide says to use clay.

## Salting

- `Salting` (`scripts/gameplay/salting.gd`; numbers in `data/survival.json` spoilage "salting"): salt in hand, right-clicked at nothing, rubs into the first stack that takes it, the off-hand first and then every other slot (the same pattern as `WoodFinish`).
- Raw meat and fish (`food_items`) take `food_g_per_kg` grams of salt for each kilogram of the stack; a fresh hide or pelt (anything whose `spoil.rots_into` is in `hides_rot_into`) takes `hide_g_per_kg`.
  Young cheese also takes salt by the existing food rate (Block, Q2052), as a prerequisite for hardening but without extending its approved keeping times or changing the brine jar recipe.
  The whole stack is salted at once, using whole portions of salt rounded up; with too little salt carried nothing happens and the player is told how much it takes.
- A salted stack carries `salted`: it spoils at `food_mult` (food) or `hide_mult` (hides) wherever it is (`Spoilage.advance`), stays apart from unsalted stacks (`Inventory.same_kind`) and says "(salted)".
- Drying or smoking on a rack keeps the mark (`ItemDefs.retype` keeps the stack's keys), so salted then dried meat keeps longest of all; roasting and boiling keep it too (below).
- Salted food is a little more filling and healing (Block, questions 2016 (b), 4020 (a) and 4021 (b); no salt need): a portion of a salted stack gives `eat_kcal_bonus` more kcal when eaten (0.1, 10% more) and gives back `eat_heal` health at once (2, Block, question 4023 (a)), both scaled down when the food has started to spoil.
  `Salting.meal` raises the kcal of the food values `PlayerSurvival.eat` uses, so the eat message, the target box's right-click line (`ItemHints.rmb_eat`), the held item's line (`GuideBook.purpose` with the stack) and a line in the inventory details (`Salting.describe`) all show the salted kcal; the item's own values in `data/items.json` stay as they are.
  Cheese is left out (salt is its hardening step).
- A salted portion roasted on a fire, boiled in a pot or tub, or roasted in the clay oven stays salted (Block, question 4022 (b); `Salting.carry` in `Spoilage.cook_entry`, `Spoilage.entry_stack` and `Oven._bake`), so cooked salted meat keeps longer and fills more too; while it waits on the fire it spoils at the salted rate.
  Portions boiled together into a stew give the stew no salt.
- Brine jars (Block, question 2012 (b); `BrineJars`, numbers in spoilage "salting" "jar"): spring brine right-clicked onto a placed pickling jar (`pickling.jar_items`) pours in, up to `brine_l`, kept on the jar as `brine_l`.
  A jar holds brine or vinegar, never both: each pour refuses the other.
  While its lid is on and it holds at least `l_per_portion` litres for each portion of raw meat and fish in it, the jar's food spoils at `jar_mult` (`Storage.spoil_mult`) and its meat and fish soak (`brine_h`, "(salting)"); after `soak_h` (48) game hours a stack is `salted`, as if rubbed with salt, and the brine drops by `soak_l` a portion (`Storage.step` calls `BrineJars.soak`).
  The jar's HUD lines say how much brine it holds and whether it is salting; the right-click line offers to pour brine in.
- No new `request_*`: salting and pouring go through `request_place` (`PlaceUses`), filling through the existing fill path, so co-op clients use them as they are.

## Art

- Block approved the crust and icon previews (2026-12-22).
- `salt_crust_1`/`_2` top textures (`tools/ground/salt_crust_textures.py`, built on the game's dirt), sides plain dirt.
- The `salt` icon and ground model, a conical heap of salt (`tools/items/salt_art.py`).
- Field guide entry "Salt springs and salting" in the food stores chapter, and a source line for `salt`.
