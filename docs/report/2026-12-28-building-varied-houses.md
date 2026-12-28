# Varied houses: crafted blocks reach, porches are not the room

Asked for by Block (2026-12-28): "Those notes need to be used to improve the building system. Realism is a main goal, but we still want creative building and freedom."
Questions 114701 (reach two blocks) and 114702 (the room is what walls enclose), both answered by Block on cards.

## What changed

- A crafted block with nothing directly under it stands if a block beside it stands, within a reach that depends on the material.
  Log, rough log, plank block and plank floor reach two blocks; cut stone, brick, mud brick, wattle and daub and the framed walls reach one (`data/survival.json` `building.hang_reach`).
- The refusal for a wider gap now says how far the block reaches and still names the hewn beam.
- `Shelters.room_at` no longer takes in a porch or eave outside the walls.

## Result of the house test

- An L-shaped house with a flat lid, a round hut with a stepped-in dome (wood and sod) and a one-block overhang in wood or sod now place every block with no beam.
  A stone dome that steps in two blocks is still refused in part: stone reaches one.
- A block over an open doorway places before the door is hung.
- A sod house with an overhang and a doorway reads as a shelter instead of partial.

## Tests

- New `tests/smoke_house_varied.gd`.
- `tests/smoke_earth_house.gd` now builds the stone roof ring two blocks out and checks that the next ring places and the middle still needs a beam; the wording it checks is unchanged.
