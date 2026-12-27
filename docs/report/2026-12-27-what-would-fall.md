# What would fall, and beam load colours (option A's last two aids)

Block chose option B on question 95101 on 2026-12-27, which includes all of option A's aids; the coordinator passed on that these two were still to build.
First draft; they finish the see-it-work aids of round 2 of simpler building (`docs/roadmap/building-simplification.md`).

## What was built

- `WhatIf.fall_if_removed(a, b)`: what a take-down of the piece at block `b` would bring down besides itself, as a tally of items.
  It runs the same rules the settling wave uses (`Shapes.supported`, `Beams.bears` for a run, `Roofs.held` for a covering) on `WhatIfWorld`, a read-only view of the world with the taken blocks reading as air.
  The world, its dirty chunks, its edit count and the beam records are not touched (a dry run that edited and restored the world would mark chunks dirty and tell co-op clients).
  Not predicted: a mined earth roof's creak and cave-in (`Mining`, which warns for itself) and loose ground slumping.
  It stops at 12 waves or 600 cells and the line ends with "+" then.
- The crosshair box of a post, wall, beam, rafter, shape piece or laid earth block (cut dirt, cut sod, packed earth) adds "Taking it down also brings down: ..." when something would fall (`BuildHints.fall_line`, from `VoxelHints`).
  It is worked out once for each piece and world edit, so aiming costs nothing after the first look.
- `LoadMarkers` (a node made in `WorldStart`, fed from `main.gd`): outlines a beam or rafter run you aim at, and every run within 14 blocks (up to 24) while you hold a beam or rafter pole.
  Green (the "can" colour of the outline set) while the run uses under 80% of its span limit, amber from 80% to 100%, red past it; red is drawn twice in the colour-blind sets, like the other "can't" outlines.
  The share is the same number the target box reads out (`span_m` over `limit_m`).

## Tests

- New step `smoke_what_if`: a stack of stone blocks (the bottom one brings two down, the top none), a beam between two piers (either pier brings the beam down, a pier elsewhere nothing), the prediction leaves the world and the beam record as they were, the real take-down agrees, the target line, and the load levels (aimed run, held beam near and far, amber at 90%, red past the span).

## Open

- Block looked at the colours (`previews/building-round-2/beam_load_colours_v1.png`) and said they look good (2026-12-27).
- A ladder leaned up a wall from the ground is recorded as an open idea, not built.
