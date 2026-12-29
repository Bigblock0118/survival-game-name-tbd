# Dug channels with a current (current design)

First draft on main (pull request 1201; decided by Block, question 116203, 2026-12-29).
Part of "Current design" in `CLAUDE.md`; when a branch changes this system, it updates this file in the same pull request.
Plan: `docs/roadmap/mills.md` ("Channels with a current"); numbers: `docs/questions/q120100-dug-channels.md`; checks: `tests/smoke_dug_channels.gd`.

- **What runs:** water in dug ground joined to a stream, pond or dam's pool runs when it also joins lower water, or opens onto lower ground (a metre or more of open air beside it), where it runs out and soaks away.
  A closed channel, or one level from end to end, stands still.
- **When it is looked at:** `WaterFlow.note_edits` hands each edited block to `WaterRaces.note`; dug water in or beside it is looked at `check_minutes` later.
  A pool that drains a layer has the channels touching it looked at too (`note_rect`), since what it drains isn't logged as edits.
  Channels dug before this was built start the first time a block in or beside them changes.
- **How it is worked out** (`WaterRaces.step`, up to 1 ms a frame of the shared `FrameBudget`): the joined water is followed column by column (`RaceTrace.follow`), then shared between the ways through (`RaceFlow`, the same sum as current through equal wires).
  So a dead arm comes out still, a fork shares the water, and a wide or deep stretch runs slower than a narrow one.
  The highest water it joins feeds it; it leaves at any lower water, and only with none at its lowest open side.
  A look that reaches land not filled yet waits for the worker threads.
- **How fast:** `speed_for` the fall over the length at the narrowest place, never more than the stream or the dam's pool it is taken from carries; `WaterPower.flow_mult` changes it with the seasons and rain, as any current.
  The source keeps its level and current.
- **Falls:** where the water drops a block or more, inside the channel or over its end into lower water, there is a spill as below a dam (`VoxelWorld.spills`, z = -1: the channel's own discharge), so it is white and a wheel beside it is breastshot with that head.
  Where it runs out over open ground it is white with no head.
- **Where it is kept:** `VoxelWorld.race_water`, an overlay of its own read by `flow_at` and `water_top`; `water_surface` and the `base_*` functions don't see it, so world generation and dams never take a channel for a stream.
  Read a channel through `WaterPower.sample` (`surface_m` is the true height of half-block water) or `flow_at`; swimming, canoes, floating things, fish, ice, drinking, the water shader (`ChunkRenderer._flow_column`) and the sound of water (`WaterRaces.near`) all do.
- **Off a dam's pool:** `DamMouths.flood` wraps `Dams.flood`: when the pool's water finds a way out through dug ground, it looks again with dug ground as walls.
  If that holds, the cut is at most `max_mouths` columns wide and its bed is right under the pool's level, the pool stands (`race`) and spills nowhere: its water leaves down the channel.
  A dug pit in the bank that leads nowhere doesn't count; a wider or deeper cut drains the pool a block, and it is looked at again there.
  The channel is part of what the pool watches (`held`), so shutting it anywhere lets the pool rise again.
- **Saved** as "races" and "race_checks" (packed arrays, read strictly); no save version bump: an older save just has none.
- **Co-op:** the host works it out; clients mirror `NetSync` key "races" (`RaceCopies.from_save`) and never step it.
- **What the player is told:** the box under the crosshair (`ChannelHints`), the tip `channels` (`data/tips/channels.json`, target "channel"), the guide page "Channels and mill races" (`data/guide/channels.json`).
- **Not built:** sluice gates, overshot wheels on a channel, water over ground nobody dug.
