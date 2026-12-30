# Lathes

Automation step 3's slice 5 (Block, questions 100807, 101906 and 101912, and the card of 2026-12-30 "Build it as planned"; plan in [`docs/roadmap/automation.md`](../roadmap/automation.md)).
The art was shown first (`previews/automation/lathe_v1.png`).
Code: `PoleLathes` (`scripts/gameplay/pole_lathes.gd`, a placed system in the registry) and `Lathes` (`scripts/gameplay/lathes.gd`, a `Machines` kind), drawn by `PoleLatheViews` and `LatheViews`; data in `data/recipes/lathe.json`, `data/hand_moves/lathe.json`, `data/items/lathe.json`, `data/guide/lathe.json`, `data/tips/lathe.json` and `data/survival.json` "machines" "lathe".

## What they turn

- Seven turned recipes (`turned_bowl`, `turned_haft`, `turned_mallet`, `turned_spindle`, `turned_line_shaft`, `turned_upright_shaft`, `turned_belt_pulley`) make the same items from the same stock as the hand recipes they are named after; no new items.
- They are made only on a lathe: their `surfaces` are `lathe` (×1.08) and `power_lathe` (×1.05), and the hand recipes have neither, so a lathe offers only turned crafts and the hands never offer them (`Workpieces.offer`).
- Together they take about 60% of the strokes the hand recipes take (question 134601), and each takes fewer than its hand recipe.

## Pole lathe (copper)

- Item `pole_lathe`: a bench two blocks long with head and tail poppets and copper centres, a springy pole on a post overhead, and a cord from the pole's tip once round the work and down to a foot treadle.
- Put up piece by piece where it will stand (its group in `data/hand_moves/machines.json`): 4 planks, 4 stakes, 2 poles, 1 cordage and copper rivets; the poppets' centres need a metal edge.
  Its front faces the player who sets it down; its axis runs along its local x.
- Right-click a blank (billet, stick, pole or plank) onto it: it is laid between the centres as a workpiece on the `lathe` surface (`PoleLathes.spot`, `Workpieces.lay`), along the lathe's axis (`lathe_yaw`, `HandMoveModels.turn_of`).
  The craft is picked as in the hands, and the marks are worked with a copper or bronze chisel (`edge` metal) as any hand move is: in order along the work, a skipped one lowering only the quality (question 109103), practice covering more (question 109102).
- Each stroke counts up the lathe's `strokes`, and its treadle goes down and the pole springs back (`PoleLatheViews`).
- E takes the work off, then the lathe.

## Powered lathe (bronze)

- Item `power_lathe`, a `Machines` kind (`lathe`), one block, powered at its shaft's ends like every machine (`DriveJoins`): two trestles and bed beams, a headstock in bronze bearings, a pulley on the drive shaft belted up to the spindle, a slide rest, a rack behind and a tray in front.
  Put up piece by piece: 2 hewn beams, 4 planks, 2 poles, a belt pulley, a bronze belt pulley, a leather drive belt and copper rivets.
- Right-click a finished turned piece (a bowl, haft, mallet, spindle or drive shaft) onto it to set its pattern peg (`set_pattern`); from then on it takes only that recipe's blank into its hopper and what the recipe adds (one kind, such as the spindle's whorl or the shaft's stakes) into its extra slot, from the hand or a chute (`Lathes.accepts`, `Chutes.room_for`).
- Right-click a copper or bronze chisel into its slide rest.
  Each piece wears it `wear_per_stroke` a stroke; while it has too little left for another piece the lathe stands and says why: whet a bronze chisel at the grindstone, re-edge a copper one with a hammer (question 3466; the spec said the grindstone for both, but the grindstone takes only bronze and iron).
- It draws `min_w` to `max_w` (30 to 400 W) and turns one piece for `kj_per_stroke` of work each stroke the recipe takes on the pole lathe (`Lathes.joules`).
  A piece is the recipe's own output (`Crafting.output_stack` on the `power_lathe` surface): the blank's quality ×1.05, held under the chisel's by the weakest-part rule.
- Finished pieces go to its tray or out of its outlet into a chute, as the other machines' do.
- E takes what it made, then the extra slot, the chisel, the blanks, and the machine.

## Entity and look

- Pole lathe: `{"type": "pole_lathe", "pos", "yaw", "stack", "strokes"}`; the workpiece on it keeps `lathe` (the lathe's id) and `lathe_yaw`.
- Powered lathe: Machines' fields plus `"pattern"` (a recipe id), `"extra"` and `"chisel"` (stacks) and `"turned"` (pieces made, for the look).
- Parts in `assets/models/power_models_lathe.json` and the pole lathe's own model, from `tools/items/lathe_art.py`: `plathe.frame`, `.pole` and `.treadle` (drawn moving on each stroke); `lathe.frame`, `.shaft` and `.spindle` (turning with the drive), `lathe.carriage` and `lathe.chisel` on the slide rest (moving along the work while it runs), `lathe.work` and the blanks on the rack (a new blank rolls down for each piece) and `lathe.made` in the tray (`Lathes.look`).

## Not built

- The spec's down-stroke cue on the progress bar: the stroke shows as the treadle and pole moving, but nothing on the HUD (that needs HUD work in `main.gd`).
- No drive pulley on the pole lathe; metalworking lathes come later in the iron age (Block, 2026-12-30; [`docs/roadmap/later-ages.md`](../roadmap/later-ages.md)).

## Co-op

- No new request: both are used through right-click (`PlaceUses`), held left click on the workpiece (the hand moves' own requests) and E (`request_interact`); everything changes on the host, and the entities carry all a client draws.
