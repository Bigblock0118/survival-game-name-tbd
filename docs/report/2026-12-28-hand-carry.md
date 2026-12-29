# Hands between swings (first person)

Asked for by Block (2026-12-28): the hands sat frozen between swings.

## Built

- `HandCarry` holds the first-person hands: breathing at rest, a figure of eight bob at a walk, the tool lowered at a sprint, a short lag behind a turn (more for heavy things) and a 0.18 s raise for a new item.
- Numbers are in `data/motions.json` "fp_carry".
- `tests/smoke_hand_carry.gd` checks each of these.

## Not built

- No off switch. The camera itself does not move, only the hands.
- The off-hand item has no raise of its own.
