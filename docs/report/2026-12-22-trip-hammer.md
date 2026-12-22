# The trip hammer (2026-12-22)

Asked for by Block (question 1473: mill power drives a trip hammer), who chose on a card that it both crushes ore and hammers copper (2026-12-22, question 1900 (c)).

- New machine `trip_hammer` (kind `trip_hammer`, `Machines`): cams on the drive press a long helve's tail down and drop its stone head, bound with copper, on an anvil stone.
  It crushes what the crushing stone and the stamp mill crush (`crushes_into`), at 12 kJ a kilogram.
  It re-edges a worn copper tool put on its anvil with the tool's `reedge_` repair recipe: durability back, and the copper hammered harder by the same blows as by hand, brittle past the hand's limit until annealed (`Machines._reedged`), 30 kJ a tool.
  It works with 20 W to 1 kW (`data/survival.json` "machines" "trip_hammer").
- Recipe: a hewn beam with a copper edge first, posts on a sill, a head and anvil pecked from two sandstone slabs, a copper band hammered from an ingot, cams.
- Art (`tools/items/power_art.py`: `trip.frame`, `trip.cams`, `trip.helve`), icon and ground model; preview `previews/power/trip_hammer_v1.png`.
  The helve rocks on its axle on the graphics card: `SpinParts` parts take a `rock` (radians, risen through most of each half turn and dropped, `rock_at`; `voxel_spin.gdshader`'s `rock` instance uniform).
- Field guide "Shafts, belts and machines" page: the trip hammer.
- Tests: `tests/smoke_power.gd` (`_trip_hammer`: what it takes, ore crushed as on the stone, a worn copper axe re-edged to full and hammered hard; the helve's rock).
- Open questions 1901 to 1903 (`docs/questions/q1900-trip-hammer.md`).
