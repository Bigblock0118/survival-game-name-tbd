# Things set down on a flat the tide has left (2026-12-28)

Block's playtest: items put down with Q were invisible, and the aim box hung in the air.
The thing set down was a bundle of thatch, which floats, on a sand flat the falling tide had bared.

## Cause

The cells over such a flat are still water in the world, and only the drawn sea (`Sea.surface_shift`) stands lower.
`FloatingItems` found the bundle "in water", lifted it to the top of those cells and drew it riding the lowered sea, which is under the sand.
Its aim box and pick-up prompts stayed where the entity was, above the ground.
Stone and other sinking things were unaffected.
Nothing was lost: the pile was there and could be picked up.

## Change

An item floats only where the sea as drawn stands at least `MIN_DEPTH` (0.1 m) over the bed (`FloatingItems.bared`).
On a bared bed it lies on the bed (`FloatingItems.settle`); it floats up when the tide comes in and comes down again as it goes out.
No save change.

## Checks

`tests/smoke_floating_tide.gd`: thatch set down with Q on a bared sand flat lies on the bed, floats up at high water and settles again at low water (it fails on the old code).
`tests/smoke_drop_keeps.gd`: every item set down with Q on grass, sand, gravel, clay, dirt and a sand flat under shallow water is still there, counted, and still there after the clock runs.
