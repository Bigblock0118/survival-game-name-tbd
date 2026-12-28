# Timber house (current design)

Part of "Current design" in `CLAUDE.md`, indexed in `docs/design/README.md`.
When a branch changes this system, it updates this file in the same pull request.

The copper age's building landmark (asked for by Block, 2026-12-28; first draft).
It has no blueprint: a player builds any shape, and a room with the right parts counts.

## Framed walls

- Three whole wall blocks of shape `full_block`, placed in one right-click with no facing: `framed_wall` (daubed), `framed_braced_wall` (daubed, with crossed braces) and `framed_plank_wall` (upright split planks).
- They seal, cover, carry what is set on them and come back whole, like the other whole wall blocks (`early-building.md`).
  Insulation: 0.7 daubed, 0.55 boards.
- Recipes (`data/recipes.json`) make 2 blocks from 2 hewn beams and a filling: a wattle panel and 2 daub, or 4 planks.
- The joints are cut with a copper (or later metal) chisel: the stage asks for `form` chisel with a metal `edge`, so a knife, a flake and the beaver-tooth chisel don't do it (`Crafting.tool_ok`; the craft panel says "a copper chisel").
  Everything else is done by hand.

## What makes a room a timber house

`TimberHouse.check` reads a closed room (`Shelters.room_at`); numbers in `data/survival.json` "shelter" "timber_house":

- at least `frames_min` (8) framed wall blocks in its walls, any mix of the three;
- a plank floor or plank block under at least `floor_share` (half) of its floor;
- a plank door in one of its doorways hung on strap hinges: the `plank_door` alternatives that use strap hinges set `metal_hung` on the door, which the placed door keeps.
  A door hung before this was added has no mark and doesn't count.

Plank floors and doors are made as before, with no copper (decided by Block, 2026-12-28).

## What the player sees

- The structure line reads "Shelter (timber house)" or "Solid shelter (timber house)".
- A closed room with some framed wall that isn't one yet lists what it still needs under Surroundings.
- The current goals list "Raise a timber house with a copper chisel" after the first copper casting.
- The journal notes "Raised a timber house" once, checked only after someone in the world has made a framed wall.
- Field guide page "The timber house".
- A first-time tip in the tips box when a copper chisel or a framed wall is first carried (`data/tips/timber_house.json`, shown by the first-time tips of pull request 1094; Block, 2026-12-28: "make sure tips and hints follow through all added content").

A timber house gives no bonus of its own beyond the walls' insulation.

## Art

`tools/items/timber_frame_art.py` draws the faces (two layouts of each side), the icons and the ground models.
