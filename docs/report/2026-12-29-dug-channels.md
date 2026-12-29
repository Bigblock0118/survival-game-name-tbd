# Water runs along dug channels (2026-12-29)

Decided by Block (question 116203), built to the plan Block approved the same day; pull request 1201.
How it works is in [docs/design/dug-channels.md](../design/dug-channels.md).

- A channel dug off a stream, a pond or a dam's pond to lower water or lower ground runs, up to a river's pace; a shut or level one stands still.
- Its falls are white water and give a wheel the power of the fall; an undershot wheel or a sluice stands beside or in it.
- A pond settles to the mouth of a channel cut into its edge and its stream leaves down the channel. Before, any such cut emptied the pond to below the cut.
- A block in it stops it, digging the block out starts it.
- Saved, and shown to co-op friends.
- The check that a trench "draws the pond down to its floor" in `tests/smoke_dam_reliability.gd` changed on purpose: the pond now stands at the trench's floor with the trench running, and drops a block when the trench is dug a block deeper.

Measured: sharing the water of a channel of 1,444 columns takes about 6 ms in all, spread over frames of about 1 ms (the first step, setting the sum up, is 2 to 4 ms in one frame on the cloud machine with a render running beside it).

- No save version bump: the new keys are optional and what the seed generates is unchanged.
- No new art or items.
- Water one block wide (channels, trenches, narrow brooks) is no longer drawn as solid white foam: `water.gdshader` keeps the foam to the sides the current runs along, and still water that narrow has hardly any.
