# How machines join the drive (2026-12-28)

Pull request 1098, asked for by Block after the forge test on build 7: "none of the mechanical stuff seems to attach together".

## What was wrong

- A shaft passes power only out of its two ends, so a trip hammer set beside a shaft's middle got 0 W, and nothing said why.
- A machine took power from every side and passed it on, so in Block's world the fan ran only through the trip hammer, whose cam shaft lay across the drive ("the hammer physically cant transfer power through the way it was placed", Block).
- A machine's shaft was chosen by the player's look among its neighbours, so a joined machine could be drawn side-on to the shaft turning it.

## What changed

- `DriveJoins` (new helper): a machine passes power only at the ends of its own shaft, in line; a machine right beside a shaft, pulley or flywheel lying the same way joins it by a short side belt (5% lost, question 109801), drawn as two small pulleys and the belt; machines turn to the drive beside them when set down or when a drive piece is laid against them; an unjoined piece says why in its set-down message and target box.
- Block's answer for a machine beside a shaft: "a belt and pulley over one block away, b joins by itself if within a block".

## Tests

- New smoke step `smoke_drive_joins`.
- No save version change: the save format is the same. A machine in an old save keeps its axis, so one fed only from a side gets no power until it is turned or moved.
