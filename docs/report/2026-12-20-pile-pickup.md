# Single and bulk pickup from piles, bulk placing from the inventory (2026-12-20)

Asked for by Block (2026-12-20): "All placed item piles should allow single item pickup and bulk item pickup, bulk placing items should pull from inventory."
Builds on setting things down on the ground (`GroundSpots`, questions 970 to 972).

## Keys

- **E (tap)** on a pile or loose stack on the ground: take one.
- **Hold E** on a pile: take the whole pile, as much as fits (the same hold that picks placed things up whole).
- **Q**: set one of what you hold down where you aim (unchanged).
- **Ctrl+Q**: set down all of what you hold that you carry, from every slot of the hotbar, basket and pouches, not just the held stack.
  Aimed at a pile of something you carry, Ctrl+Q adds all of it you carry to that pile, whatever you hold.

## What changed

- `Interactions` passes 1 to `GameAuthority._pickup` for a tap; `TakeUp` now works on item piles of more than one and takes the rest.
  The target box shows "E: Pick up one" and "Hold E: Pick up the whole pile (N)".
- `_pickup` takes `most` and splits the pile with `Inventory.piece_of` and `Inventory.drop_front`, so a pile of mixed sticks keeps its tally of trees right (before, a partial pickup lowered only the count).
- `GroundSpots.set_down` takes `ALL_CARRIED` (-2): it gathers the slots with `like_slots` and sets each down in turn until the block is full.
  No new request: `request_drop` already carries the count, so co-op clients need no change.
- Field guide (carrying), HUD help and the README key table say the new keys.
- No save change.

## Tests

- `smoke_ground_spots`: a tap takes one bone, hold E the rest; hold E is offered on a pile and not on one thing; Ctrl+Q sets down 131 chert from 3 slots in one pile; Ctrl+Q at the chert pile holding a bone adds 5 more chert and keeps the bone; Ctrl+Q off the pile sets down the bone; one stick off a mixed stick pile keeps its tally.
- The main suite's drop checks take a whole pile with hold E now.

## Open

- Questions 1160 to 1162 (which keys, whether hold E gathers like piles beside, Ctrl+Q at a pile).
