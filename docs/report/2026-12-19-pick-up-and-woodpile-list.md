# Hold E to pick things up, and the woodpile list (2026-12-19)

Asked for by Block after his 2026-12-19 playtest: "need to be able to pick up placed items easier" and "need a way to choose what to pull from a woodpile".
Block chose hold E and a woodpile list on a card.
Branch `claude/project-thread-elpjhs`.

## What the player sees

- **Hold E on anything set down** (a basket or box, a rack, a tub, a mortar, a trap, laid craft stock, an unlit fire's tinder and wood, a woodpile, a torch pushed into the ground...) and it comes up whole, with what is in it, after about half a second.
  The work bar under the target fills while E is held, and the target box shows "Hold E" with what it will do.
  What is inside goes into the hotbar and basket first, as far as there is room; the thing itself comes last, so nothing is dropped.
  A big storage basket or box is emptied into your slots and picked up in the same hold; a small basket comes up with everything still inside.
  If something doesn't fit, it stays where it was and you are told.
- **A tap of E does what it did before** (open a basket, take a piece off a rack, open a workpiece's panel); on these things it now acts when E comes up, so the game can tell a tap from a hold.
- Hold E never takes a burning fire, a charcoal mound, a hive with bees in it, a hitched hauler or an animal, and never throws away a half-knapped or half-carved piece (abandoning one stays a choice in its panel).
- **The woodpile list:** E on a woodpile holding more than one kind of wood opens a small list, driest first: each kind with its count, wood, condition and how far it has seasoned, and "Take 1" and "Take all" buttons.
  "Take the whole pile" at the bottom takes everything that fits.
  E or Esc closes it.
  A pile with only one kind still gives a piece straight away on E.

## How it works

- `TakeUp` (new helper, `scripts/gameplay/take_up.gd`): `holds(e)` says which entities hold E works on (also read by the player to decide whether to wait for the hold), `route` picks the thing up by calling each type's own E again until it is gone, the inventory is full or it only describes itself, so every type keeps its own rules.
  Storage is emptied slot by slot into the inventory and then taken up through `Storage.take_up`; a woodpile goes through `TakeUp.take_all`.
- `GameAuthority.request_take_up(pid, target)` and `request_woodpile_take(pid, id, index, item, count)`, both forwarded for co-op clients (`ReplicaAuthority.FORWARDED`); a take-up plays the gather motion on other players.
- `Woodpiles.interact` returns `open_woodpile` for a mixed pile; `Woodpiles.take_chosen` takes the chosen wood, finding it by item if the pile changed since the list was drawn; `Woodpiles.take` and `by_dryness` are shared with `TakeUp`.
- `WoodpilePanel` (`scripts/ui/woodpile_panel.gd`) is the list; it refreshes twice a second and closes when the pile is gone or out of reach.
- `Player._step_e_hold` times the hold (`TakeUp.HOLD_S`, 0.4 s); `take_up_progress()` feeds the HUD work bar.
- No save change.

## Tested

- `tests/smoke_take_up.gd` (step `smoke_take_up`): which things hold E works on; the woodpile list opens on a mixed pile, takes the chosen wood (not the driest), takes all of a kind, refuses wood that isn't there, and a one-kind pile still gives a piece; hold E takes a whole pile, and takes nothing with a full inventory; a big storage basket is emptied and picked up, a bark basket comes up with its sticks inside; a laid stick, a drying rack with bark, and an unlit fire's tinder and wood all come back.
- The M4 woodpile check in `tests/smoke_test.gd` now expects the list on a mixed pile (intended change).
- `tests/boot_test.gd`: the HUD offers "Hold E" and the list on a woodpile; the list opens with a row per kind and closes; a quick tap opens the list, a held E fills the bar and then takes the whole pile.

## Left open

- Questions 770 (hold length) and 771 (one-kind piles) in `docs/questions/q770-pick-up-and-woodpiles.md`.
