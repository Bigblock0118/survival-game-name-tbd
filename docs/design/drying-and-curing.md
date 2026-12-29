# Drying, retting, seasoning and smoking (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Drying and retting take **game time**.
  Green wood seasons only stacked in a woodpile (`Woodpiles`): raw timber in 48 game hours, firewood in 24, kindling and scraps in 12.
  Wet peat turves dry the same way in 72 game hours; a pile of only turves is a peat stack (`docs/design/granite-moor.md`).
  Right-click stacks one piece; Shift with right-click stacks as much of the held stack as fits under the pile's weight, worst stick first, and the rest stays in the hand (Block, question 2316; `Woodpiles.add(..., whole)`, from the target's Shift flag `lay` in `PlaceUses`, as fires do).
  E on a pile with one kind of wood takes a piece of it; with several kinds it opens the woodpile list (`WoodpilePanel`; asked for by Block after the 2026-12-19 playtest), one row per kind, driest first, with how far each has seasoned, where "Take 1" or "Take all" takes the chosen wood (`request_woodpile_take`, `Woodpiles.take_chosen`, which finds the row's wood by item if the pile changed meanwhile).
  Hold E, or the list's "Take the whole pile", takes everything that fits, driest first (`TakeUp.take_all`).
  Fibre rets in 24 hours only while lying on the ground; birch bark instead dries in 24 hours only hung on a drying rack (`DryingRacks`; an item's `cure_where` overrides its material's rule).
  The rack also dries raw fish, meat, cattail roots and nettle tops into dried food that keeps far longer (`dries_into`, `dry_h`; faster in sun and by a fire).
  E takes off what is done first, then what is furthest along (`DryingRacks._along`): wet clothes by how dry they are, and what both dries and smokes by whichever is further.
  Ceps, chanterelles and morels dry there too, hung only once the player knows the kind (Block, question 2025; `Mushrooms.rack_refusal`, `docs/design/mushrooms-and-poisoning.md`).
  Right beside a burning or glowing fire the rack smokes raw fish and meat instead (`smokes_into`, `smoke_h`, `Smoking`): quicker, keeps longer, and hardwood smoke beats resinous softwood.
  Fish frames are racks for fish only, of one to three bars (20 to 60 fish), where split fish dry faster and cold drying makes stockfish (`FishFrames`, `docs/design/fish-frames-and-seines.md`).
  Green or fresh stock works at lower quality.
  Crafted items keep the quality they were made with.
