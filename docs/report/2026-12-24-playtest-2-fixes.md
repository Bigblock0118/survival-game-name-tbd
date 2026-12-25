# Second Stone Age playtest fixes (2026-12-24)

Pull request 855, branch `claude/project-thread-7xehdc`, asked for by Block.
The second Stone Age playtest on main 832c8cf found three medium problems and a related low one; this branch fixes them.
No save version change, no data file change, no questions claimed or answered.

- **Fire right-click line (finding 1, and low finding 4).**
  The line said "The X won't help the fire" for the unfired pot, cut grass, native copper, tin, the bellows and a mould, each of which did its job when clicked, because `FireHints.rmb` didn't ask the fire work that `PlaceUses.route` and `Fires.add` hand an item to first.
  `FireHints._work_rmb` now asks the same checks in the same order and says what the click will do ("Set the unfired clay pot in the pit to fire", "Pack the cut grass round the pots", "Into the crucible with the native copper nugget", "Pump the bellows", "Pour the molten copper into the mould"), greyed with a reason where the click would be refused (no crucible, not molten yet, nothing burning, already a crucible).
  A pot at a pit with tinder or wood on it says "Take the tinder and wood back first (hold E): pots go in a bare pit", in the line and in the refusal (`Fires.pot_pit_refusal`).
  Fungus tinder at a fire now reads as catching an ember or lighting the tinder (the 7 changed lines of `tests/golden/target_hints.txt`).
- **Yarrow's aim box (finding 2).**
  Every wild plant had a 0.8 by 0.7 m box, far bigger than a yarrow (its models are 0.16 to 0.55 m), so it hid a pot set down in it and the fire pit beside it.
  `EntityManager.plant_aabb` sizes it to the species' full height (0.3 to 0.8 m across, 0.25 to 0.7 m tall, never bigger than before), and `EntityManager.raycast` treats plants as soft: something else the look line meets within 0.9 m behind where it enters a plant's box wins the aim.
- **Held actions on a new target (finding 3).**
  Pull request 848 already stops a hold whose refusal holding can't change ("It's already burning" once).
  The rest of finding 3 was the hold carrying on to the next thing: "You can't dig grass with fire drill" x43 once the aim slid off the fire, and drilling the fire pit x8 after pulling a yarrow.
  `HeldStop.moved` keeps the thing the hold first worked on (an entity by id, any block or water as the ground) and stops the hold when the aim reaches a different one; a fresh press works on it.
  Ground to ground (digging along), a workpiece's cells and a moment looking at nothing keep going.
  A felled tree's log or a finished workpiece's item is a new thing, so taking it up needs a fresh press.

## Tests

New step `smoke_playtest_2_fixes` (`tests/smoke_playtest_2_fixes.gd`): each item's right-click line at a fire is possible and the click works; a mould before the copper melts is greyed and refused; the pot and grass lines at a bare pit, the laid-pit line and refusal; the yarrow box size, a pot inside it winning the aim and the yarrow aimed at once it's gone; the held-action rules above.
