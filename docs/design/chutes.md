# Moving things: hoppers, chutes, the sorting gate, conveyors and elevators

Step 1 of automation (asked for by Block, 2026-12-28: "we need more machines and mechanical components to add automation"; plan in `docs/roadmap/automation.md`, questions 100801 to 100804 in `docs/questions/q100800-automation.md`).
Code: `Chutes` (`scripts/gameplay/chutes.gd`), `ChuteViews`, `ChuteHints`; the conveyor and elevator are `Machines` kinds drawn by `DriveViews`.
Art and models: `tools/items/chute_art.py` (preview `moving_things_v1.png`, OK'd by Block, 2026-12-28), models in `assets/models/voxel_items_chutes.json`.
Smoke step: `tests/smoke_chutes.gd`.

## Pieces

- **Hopper** (`plank_hopper`): a plank box on legs holding `hopper_slots` stacks (6).
  It lets its stacks down its spout into what stands on the block in front: a machine's or mill's hopper, a set-down basket or box, a chute or gate, another hopper, a conveyor or elevator.
  With its back against a machine or mill it takes in that machine's `done` stacks (its outlet).
  Right-click fills it; E gives its last stack back, then the hopper itself.
- **Chute** (`plank_chute`): a block-long trough falling from 85 to 45 cm.
  What goes in its high end slides out of its low end onto the next thing on the same block or one block lower.
  Nothing goes into a chute's low end, and a route that loops stops.
  A chute with its high end against a machine or mill takes that machine's `done` stacks; right-clicking a thing onto a chute sends it down at once.
- **Sorting gate** (`sorting_gate`; Block, question 100804 (a)): a chute with a flap.
  Right-click a thing onto it to set `sort` to that item: it runs straight on, everything else goes out of the side trough, to the right of the way it faces.
  E clears `sort`, then everything runs straight on.
- **Belt conveyor** (`belt_conveyor`, `Machines` kind `conveyor`) and **bucket elevator** (`bucket_elevator`, kind `elevator`): powered, built with copper tools (Block, question 100803 (a)).
  They join a mill's drive like any machine (all four sides take power), ask for power only while they hold something, and carry their `load` out of their outlet: the conveyor's own block toward the way it faces, the elevator two blocks up (then one up), so its spout tips into a hopper standing beside it or onto a floor above.
  The power reaching them pays `kj_per_kg` for each kg moved (`data/survival.json`, `machines.conveyor` and `machines.elevator`); with nowhere to put things they bank no more work than the load needs.
  They are set square to the blocks, carrying away from the player.

Chutes and hoppers are made from planks with stone tools (Block, question 100803 (a)).
A container (anything with `container` in its item data) is never moved: it goes in by hand, emptied first.

## How things move

- A batch at a time (Block, question 100802 (a)): a hopper, a chute behind a machine or a powered carrier follows the chutes from its outlet (`Chutes.route`) to the first thing that is not a chute or gate, and moves as much as that thing has room for (`room_for`, `put_into`) in one go.
  Nothing lies in a chute between steps, so nothing is lost or doubled; what doesn't fit waits where it was.
- Stepped in the curing pass near players (registry `step`; the carriers through `Machines.step`), so a line nobody watches catches up when a player returns.
- What takes things: machines that accept the item (the trip hammer only iron hot from a blown forge beside it, question 99807), mills that grind it while their stones aren't blocked, set-down storage that accepts it (pits too), hoppers, and carriers.
- Outlets are pulls: a hopper or chute behind a machine or mill takes its `done` stacks, so `Machines` and `Mills` keep their own E for what they made.

## The look

- Each chute a batch passes counts it (`slid`, `slid_item`); `ChuteViews` then draws three of that item sliding down it over 1.2 s.
- A conveyor or elevator holding something draws up to three of it riding along the belt or up the buckets, moving while power reaches it (`DriveViews._riding`, `RIDE_PER_S`).
- A gate set to a thing shows it hung on its peg.

## Entities

- `{"type": "chute", "kind": "chute" | "hopper" | "gate", "pos", "yaw", "stack", "by"}`; a hopper adds `contents` (slots, null or a stack), a gate `sort`; chutes keep `slid` and `slid_item` for the look.
- The carriers are machine entities (`docs/design/mechanical-power.md`) with `load` and `work`, plus `carried` (a count for the look).
