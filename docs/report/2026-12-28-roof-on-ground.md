# A roof that comes down to the ground no longer pulls the ground up with it (2026-12-28)

- Kyle's picture showed a sheer slab of dirt under a steep roof's edge, with a second grass edge a metre above the first ("dirt texture broke on the building").
- Cause: the roof gap filler added the same day (`ChunkMesher._roof_infill`, Block: "the roofs shouldn't have gaps") carries the block under a roof piece up to the slab, and it took plain ground for a wall when the roof's foot stood on it.
- Now it fills up to the slab only over built wall blocks: natural ground is marked `ground` in `data/blocks.json`, loose heaps (`falls`) don't count either.
- A roof on the ground gets a low strip of plain earth under its eave instead, a quarter of a metre deep, with no grass edge (`_ground_strip`; Kyle picked the strip over leaving the gap open); its gable ends stay open.
- Laid sod and dirt, packed earth, cob, brick and dry stone still close the gap, and so does a turf wall whose top sod has rooted into grass while it waited for its roof (it is drawn as the sod wall it is).
- One case is left open: at every 16th block of height the mesher can't see the second block down, so a rooted turf wall whose roof starts exactly there shows the old gap.
- Drawing only: no save change, and nothing about collision, rooms or support changed.
- Tests: `tests/smoke_slate_roofs.gd` (`_infill_ground`).
