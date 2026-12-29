# Threshing floors and crushing stones (`Pounding`)

Asked for by Block (2026-12-21: "add juicing, threshing and crushing").
Block chose beat then toss for threshing (question 1480) and a crushing stone for crushing (question 1485).
Juicing (mash then strain, question 1495) is its own branch and design file.

## One helper for places you pound things on

- `Pounding` (`scripts/gameplay/pounding.gd`) runs every place where things are laid down and beaten: entity type `pounding`, with `kind` either `threshing_floor` or `crushing_stone`.
- The entity keeps `pos`, `yaw`, `stack` (what it lies on: a rawhide or woven mat, the crushing stone item, or `{}` for bare ground), `heap` (the stacks on it, oldest first) and `work` (work done per step key on the portion being worked).
- Settings per kind are in `data/survival.json` "pounding": the bases a floor can lie on, `max_load` (portions still to be worked that fit), the refuse and tool hint texts, and `steps`.
- Each step names an item key (`threshes_into`, `winnows_into`, `crushes_into`), the tools that work it with their work per swing, the swing time and an optional `wind` block.
- An item says what a portion becomes: `{"item", "count", "takes", "work", "also": {item: count}}`.
  `takes` items of it (default 1) make one portion, `work` is the work a portion needs, and `also` is what else falls out (straw, chaff, picked ore).
- Holding LMB with a step's tool on the place swings (`GameAuthority.request_swing`, swing time from the step), adding the tool's work times the tool's quality speed (real tools only: a stick isn't a tool); a step with wind also multiplies by the wind where the place is.
  The held item is read with `Inventory.held`, since `held_tool` gives HAND for a stick or the grain-tossing basket.
  The tool wears like any tool swing; the stick doesn't wear.
- A finished portion goes on the heap as its outputs and the next portion starts.
- E takes the newest finished stack first, then unworked stacks, then the base (a bare floor disappears once empty).
  Hold E takes the crushing stone up with what's on it, like the mortar.
- `Pounding.work_step(a, id, e, step, amount)` adds work with no player, for a mill or a powered thresher or stamp mill (the mechanical power thread's hook).

- By hand each step is worked place by place, with marks on the heap, since 2026-12-29: see [work stations by hand](stations-by-hand.md).

## Threshing and tossing (question 1480)

- Ears (`einkorn_ears`, `barley_ears`) no longer grind in the mortar.
- Right-click ears onto packed earth, trail earth, packed gravel or bare rock to lay a bare threshing floor there, or onto a rawhide or woven mat lying on the ground to spread them on it.
  A rawhide right-clicked on the ground still starts a strip workpiece and a woven mat still makes a bed, so a hide or mat floor starts from one already lying there.
- Beat: a stick, club, throwing stick or wooden mallet beats one ear into husked grain (`einkorn_threshed`, `barley_threshed`) and straw (`threshes_into`).
- A flail (`flail`: a handle and a swinging stick joined by cordage, recipe `flail`; Block, question 1483) beats twice as fast as a club (2.0 work a swing, same swing time); it is also a rough weapon (`strike`).
- Toss: toss husked grain with a grain-tossing basket (woven from cut grass and cordage) to get clean grain and chaff (`winnows_into`).
  Wind helps: still air gives 0.4 of the work (tossing and fanning by hand), a 4 m/s breeze 1.5, and stronger wind falls back toward still air as the grain blows off with the chaff (`Pounding.wind_mult_at`, wind from `Wind.at` at the floor).
  A fixed climate (tests) is calm.
  Inside a closed room (a shelter or solid shelter by `Shelters.evaluate`) the air is still, so a toss gets the still-air number whatever blows outside (`Pounding.indoors`, `Pounding.wind_ms`; Block, question 1484).
- Straw lines storage pits, goes in compost and tempers clay; chaff goes in compost and tempers clay.
  Straw is also bedding (`straw_bedding`, a two-block `straw_bed`), thatch (`thatch_bundle_straw`), daub (`daub_straw`) and a poor fodder for kept goats and sheep (husbandry `portions`; Block, question 1487).

## The crushing stone (question 1485)

- A flat sandstone slab knapped flat on top (recipe `crushing_stone` from a `sandstone_slab`), set down like the mortar (right-click where it should lie).
- Copper ore no longer has a recipe on a stone surface (the old `crushed_ore` recipe is gone): right-click ore onto the stone and crush it with the stone maul, or a hammerstone at half speed.
  4 ore give 3 crushed ore and 1 picked ore, as before; crushed ore still washes in the dish or the sluice.
- A granite or basalt slab (`granite_slab`, `basalt_slab`: quarried whole from granite and basalt like the sandstone slab, set down as slab blocks) pecks into a crushing stone too (recipes `crushing_stone_granite`, `crushing_stone_basalt`; Block, question 1486).
  The stone's rock is its percussor part's material (`Pounding.stone_material`) and shows in its colour (`PoundingVoxels`) and its target box title.
- Every crushing swing wears the stone (`Pounding.wear_stone`, rates in `data/survival.json` "pounding" "crushing_stone" "wear": sandstone 1.0, granite 0.4, basalt 0.3 of a use; the item's `durability` is 400 uses at quality 50).
  A worn-out stone crumbles into 2 rubble of its rock and what lay on it falls to the ground.
  The target box shows "worn N%" from 10% on.
- Bones crush into bone meal (a field fertilizer in `data/soil.json`), mussel shells into shell grit (a clay temper), and granite, limestone, sandstone, shale and basalt rubble into gravel.
- A crushed-ore workpiece left in an old save (from the removed recipe) is turned back into its ore lying there when the save loads (`Workpieces.drop_unknown`).

## The saddle quern (question 1488)

- A third kind of place, `saddle_quern` (item `saddle_quern`, a long dished bedstone chipped from a sandstone, granite or basalt slab: recipes `saddle_quern`, `saddle_quern_granite`, `saddle_quern_basalt`), set down like the crushing stone.
- Grain, dried cattail root and acorns (`rubs_into`: 4, 3.5 and 4 work a portion, against the mortar's 6, 5 and 6) are rubbed into flour, cattail flour and acorn grits with a rubbing stone (`rubbing_stone`, chipped from a hammerstone; a hammerstone works at half speed).
  8 portions fit in the dish, against the mortar's 4.
- The mortar still grinds all of these, only slower; the stamp mill and trip hammer on water power stay with the mechanical power work (question 1488's second half, already built).
  Rotten food in the mortar is recoverable with E, but no longer counts as a grindable ingredient; the hammerstone neither works nor wears if the load cannot grind.

## Looks and hints

- `PoundingVoxels` builds the voxel mesh (cached per look): a hide, mat or bare patch, or the slab, with up to four heaps in their own slots: ears drawn as a sheaf, straw as a flat bundle, everything else as a mound in the item's colour.
- `PoundingHints` fills the crosshair box (one "Hold LMB" line per step with the work left, the wind while a grain-tossing basket is held, the E line) and the right-click lines (put on, refuse text, spread or set down here).
- Leads-to lines come from `WorldUses` (threshes, tosses, crushes).

  Heaps with places still to work are drawn by `StationMarks` instead.

## Co-op

- Placing, swinging and taking go through the existing `request_place`, `request_swing` and `request_interact`, which `ReplicaAuthority` already forwards; the entity syncs like other entities.

## Tests

- `tests/smoke_pounding.gd` (step `smoke_pounding`): the data, threshing on bare ground and on a hide, winnowing in calm air, the wind curve, crushing ore, bones, shells and rubble, the mill hook, and an old crushed-ore workpiece dropping its ore.
  Other tests crush through its `crush_all` helper.
