# Harpoon on a line

Asked for by Kyle (2026-12-24): "a bone harpoon on a line for seals and big fish".
How a struck animal is landed, the bone point, the 15 m rope and misses pulled back were Kyle's pick on the card "Play it and haul it in" (2026-12-24), and the throw reaches as far as the line (Kyle, 2026-12-24: "keep the reach as long as the rope").
First draft on branch `claude/project-thread-h4c5jz` (pull request 788); open questions 4850 to 4854 in `docs/questions/q4850-harpoon-line.md`.

## The tool

- `harpoon_line` ("Harpoon on a line"): a pole, a barbed point, 2 cordage and a rope, made like the barbed harpoon with one more step, tying the line at the binding and winding it round the shaft (recipe `harpoon_line`).
- Its throw names `line_m` (15 m), and its `range_m` is the same 15 m: a smoke check keeps the two equal.
  Any tool whose `throw` has `line_m` is thrown on a line (`HarpoonLines.is_line_tool`).
- It strikes and thrusts like the barbed harpoon (4.3 m, four times as hard on fish).
- A barbed point can now be ground from a bone splinter as well as antler (recipe `bone_barbs`); bone is a little harder and less tough than antler, so a bone point wears sooner.
- Art: `tools/items/harpoon_line_art.py` draws its voxel cells (`assets/models/voxelized.json` "harpoon_line", held through `HeldModels.PACK`) and its icon.

## On the line

All of it is in `HarpoonLines` (`scripts/gameplay/harpoon_lines.gd`), numbers in `data/animals.json` "harpoon_line".

- **Fast in it.** A thrown line harpoon that strikes an animal and doesn't kill it stays in it (`Hunting.throw` hands off to `HarpoonLines.after_throw`): the player dict gets `line_to` (the animal's id) and `line_addr` (the harpoon's slot), and the animal gets `line` {`pid`, `len`, `strain`}.
  The harpoon stays in the hand; a second throw is refused while the line is out.
- **Held.** `Animals.step_all` steps a held animal every frame (never as a far one) and then calls `HarpoonLines.after_step`: if its step took it past the line's length, it is put back where it was.
- **Tiring and strain.** At the end of the line and fleeing, the animal tires `struggle_drain` times faster on top of running (`AnimalStamina`), and strains the line `pull_strain_s` a second times its stamina times its pull (its full health over `pull_hp`, clamped); slack, the strain eases.
- **Hauling.** Holding right click with the line out calls `request_haul_line` a beat every `haul_s`: the animal comes `haul_fresh_m` nearer when fresh up to `haul_spent_m` when spent, the line is taken in behind it, and each haul adds `haul_strain` times its stamina times its pull.
  It stops `close_m` away ("at your feet: strike it"), rises toward the surface in water, is dragged out onto a shore, and can't be dragged up a bank higher than `bank_m`.
- **Snapping.** At `snap_strain` (moved by the harpoon's quality) the line snaps: head and line are lost with the animal, and a pole (the shaft) is left in the slot.
- **Letting go.** Another hotbar slot, or walking `tear_slack_m` past the line, tears the head out: the harpoon is left lying where the animal was (`HarpoonLines.tick`, once a tick for each player).
- **Kills.** When the animal dies (a carcass now), the next tick frees the line and the harpoon stays in the hand.
- **Misses.** A miss is hauled back: the harpoon stays in the hand and the next throw waits `haul_back_s` more.
- **Seeing the throw (Kyle, 2026-12-26: "it won't throw and it's not clear how to use it").** A throw that doesn't stay fast (a miss, or a kill) leaves `line_cast` {at, t, s} on the player: `HarpoonLineViews` sends the harpoon head out along its line to where it flew in 0.3 s, then hauls it back to the hand over `haul_back_s`; the authority drops `line_cast` after 5 s.
  Before, the harpoon never left the hand on a miss, so nothing showed that it had been thrown.
- **The target box.** Wherever a throwable is aimed (ground, water or a thing), the right-click line says so (`ItemHints.rmb_throw`): "Throw the harpoon (on its 15 m line)", "Hold to haul in the line" while it is fast, "Throw the wooden spear" for spears; over an animal `AnimalHints` keeps its own line.
- The target box says "on a harpoon line" (`Animals.describe`).

## Drawing and co-op

- `HarpoonLineViews` (`scripts/entities/harpoon_line_views.gd`, added in `WorldStart.surroundings`) draws each player's line from their hands to the animal: eight thin boxes sharing one mesh and one material, sagging when slack and straight when taut (`HarpoonLineViews.points`).
  It reads the player dicts and the animals only, so clients draw every player's line.
- `request_haul_line` is forwarded for co-op clients (`ReplicaAuthority.FORWARDED`); the line's state lives in the player dict and the animal, which clients mirror.
- Seals, porpoises, basking sharks and whales come from the sea animals work (pull request 776 and the seals pull request after it); the line works on any animal, so they need nothing more from here.
