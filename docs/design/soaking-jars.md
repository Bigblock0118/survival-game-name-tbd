# Soaking jars and oak-bark tanning

The lidded soaking jar (Block, 2026-12-23, question 3534 (b): the first soaking vessel is a lidded clay jar, the kind pickling uses).
First draft; its open questions are 3860 to 3869 (`docs/questions/q3860-soaking-jars.md`).
Helper: `SoakingJars` (`scripts/gameplay/soaking_jars.gd`); numbers in `data/survival.json` "soaking_jars".

## The jar

- `unfired_soaking_jar` is coiled from 12 clay (`recipes.json` `unfired_soaking_jar`), dries 60 game hours and fires into `soaking_jar` in a pit or the kiln, like other greenware.
- `soaking_jar` is a vessel (`"vessel": true`, 40 litres, `lift_full` false, pitch seals it): it is set down like a tub (`HotStones.set_down`) and filled and drawn from with containers (`Liquids.use_on_vessel`).
- The clay pot lid closes it (`pot_lid` "closes" lists it; `Pottery.jar_for_lid` and `close_jar` take a set-down soaking jar, keeping the lid on its stack under "lid").
  While the lid is on, nothing goes in or out: every right-click onto it is refused (`PlaceUses`, `refuse_lidded`), tongs too, and E lifts the lid off first (`lift_lid`, in `Interactions` and `TakeUp`).
- The model is the box jar `PotModels.BOXES["soaking_jar"]`, its liquid showing in the mouth (water, brown tan liquor, milky limewater; `liquid_colour`), with the pot lid on top when closed (`StorageMeshes._soaking_jar`).

## Oak-bark tanning

- Oak trees and logs peel oak bark (`oak_bark`) with a sharp flake or knife, as birch peels sheets and elm bast (`Gathering.peels`, `strip`).
- Oak bark right-clicked onto a jar of plain water, `bark_per_l` a litre (10 for a full jar, at least 1), turns it to tan liquor (liquid `tan_liquor`, not to drink) and starts it steeping ("steep_h" on the jar's stack); after `steep_h` game hours (48) it is ready. Liquor poured in from elsewhere counts as steeped.
- A hide whose `brain_tan_*` recipe makes a smoked result goes into the liquor (`l_per_hide`, 5 litres each): a dehaired hide tans into leather, a scraped pelt into its tanned fur, in the count its recipe makes (a red deer hide gives 3 leather), with no brains and no smoking (`tans_into`).
- Hides tan only while the lid is on and the liquor has steeped (`SoakingJars.step`, from `HotStones.step_all`); after `tan_h` game hours (96) E lifts one out tanned, its quality times `q_mult` (1.1), "oak_tanned" on the stack, taking `l_taken` (1 litre) of liquor with it.
  Lifted out sooner it keeps its hours ("tan_h") and goes on from them when it goes back in.
- Oak-tanned stacks are named "Leather (oak-tanned)" and "Oak-tanned wolf fur" (`ItemDefs.stack_name`) and never stack with brain-tanned ones (`Inventory.same_kind`); every recipe that takes leather or fur takes them.

## Lime and brine

- The jar is a vessel, so lime putty stirred into its water makes limewater and dehairs hides as in a tub (`Liming`; `docs/design/kiln-and-lime.md`).
- Brining stays in the lidded storage jar (`BrineJars`, question 2012; `docs/design/salt.md`), whose food slots it uses.

## Art

- Icons: `textures/generator/soaking_jar_icons_voxel.py` in the project files (the unfired and fired jar, oak bark); preview `previews/soaking-jar/soaking_jar_icons_v1.png`.

## Tests

- `tests/smoke_soaking_jars.gd` (step `smoke_soaking_jars`): bark into water, too little bark, steeping, hides in, the lid barring the way, tanning only under the lid, a hide lifted out early, leather and fur coming out oak-tanned, limewater in the jar.
- `test_m2_gathering` peels a slab of oak bark with a flake.
