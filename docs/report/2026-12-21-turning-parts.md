# Turning parts turned by the graphics card (2026-12-21)

Item 9 of the efficiency audit (`docs/report/2026-12-21-efficiency-audit.md`); Block asked for every remaining item to be worked on (2026-12-21).
Branch `claude/turning-parts`.

## What changed

- `SpinParts` (`scripts/entities/spin_parts.gd`) and `voxel_spin.gdshader`: a mill's wheel or sails and a drive train's shafts, cogs, pulley wheels, cams, drums and whirls are turned in the vertex shader, and a stamp mill's stamps lifted there, from each part's axis, speed and the angle it had at a moment (`instance uniform`s on one shared turning mesh per part).
  The clock is a new shader global, `spin_time`, set once a frame by `SpinParts.tick` and started again from 0 every 10 minutes so 32-bit floats stay exact (the views anchor their parts to it again).
- `DriveViews` and `MillViews` send a part's speed only when it changes (every half second at most for a drive network, on a power change for a mill or machine); nothing is rotated in GDScript each frame, so the 64 m and 96 m turning limits are gone.
  A windmill's body still swings round to the wind on the CPU.
- The pixels are worked out before the turn, so they stay on the part, as before; turning parts still cast no shadow, and their bounds cover every angle.

## Numbers

Headless, 4-core cloud CPU: 1,000 shafts and stamp mills took 1.9 ms of every frame in `DriveViews.process` (200: 0.25 ms); now under 0.01 ms.
Lavapipe pictures of a shaft, gear box, pulley, stamp mill, thresher, rope walk, windmill and waterwheel set to the same angle in the old and new builds differ in 5 and 2 pixels of 720,000.

## Tests

New step `smoke_spin_parts`; `smoke_mills` and `smoke_power` check the speed sent to the graphics card instead of a node's turn (changed on purpose: the nodes don't move any more).
