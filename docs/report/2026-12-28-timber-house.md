# Copper age timber house (2026-12-28)

Asked for by Block: a copper age landmark of pegged frames, plank floors and hinged doors, cut with copper tools.
Design: [timber house](../design/timber-house.md).

- Three framed wall blocks (daub, crossed braces, upright boards), cut with a copper chisel, two from two hewn beams and a filling.
- A closed room with 8 framed wall blocks, a plank floor under half of it and a plank door on strap hinges reads "timber house"; the goals list, the journal and the field guide point at it.
- Nothing that could be made before is locked (Block, 2026-12-28): plank floors and doors are unchanged, except that a door hung on strap hinges is now marked.
- A door hung on strap hinges before this change has no mark and doesn't count.
- Two first-time tips in `data/tips/timber_house.json` (Block: tips and hints follow through all added content); they show once the first-time tips work (pull request 1094) is in.
- New step `smoke_timber_house`.
- Also fixed: a thatch or slate roof on any whole wall block piece (log, plank, framed and the other wall blocks) showed a gap under its edges, because the mesher only filled it over full cube blocks (it did so on main too).
- The same filling is now drawn from both sides: from indoors sky showed through it at the gable corners.
- No save version change: new block and item names only.
