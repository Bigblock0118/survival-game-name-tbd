# Co-op: joining makes less land at once (2026-12-28)

From Block's co-op playtest of test build 6: the joined player froze for long stretches (40 to 64 s on Kyle's PC).
The link dropping on a long frame is fixed separately (Kyle's pull request 1029).
This branch goes after the freezes themselves, measured with a host and a joiner run in the cloud on Block's World 18 (save 102).

## What was slow

- Restoring a full pool's spill read the blocks under it to find its head of fall, and where that land wasn't made yet the read made it, region and all: 4 to 7 s a pool.
  Block's world has six full beaver ponds in six regions: about 24 s of the join, the same on every load of the world by the host, and again on a client whenever one of the host's pools changed (`Dams.mirror`).
- Drawing another player far off asked whether they were swimming (`RemotePlayers._deep`), which made the land under them: up to 17 s of a join, for a joiner drawing the host 1.5 km away.
- Taking the host's world made every region within `keep_m` of the joiner in one frame (view + 160 m, at least 384 m), where a load makes only the view's (view + 48 m).

## What changed

- `Dams._set_spill` reads the head only where the land is filled (`Dams.head_at`); elsewhere it keeps -(level + 1) and `VoxelWorld.spill_info` reads it when first asked.
- `RemotePlayers._deep` reads only filled land.
- `NetSession._h_welcome` applies the snapshot with `keep_m` lowered to `WorldStart.start_reach` and puts it back after; the rest is left to `ReplicaAuthority._make_land_ahead`.

No save version change and no protocol change; the commits apply cleanly on test build 6 (5522bd479).

## Measured (cloud, 4 cores, Block's World 18 on build 6 with these commits)

- The join's reading of the host's world: 24 to 30 s before, 0.2 to 0.3 s after.
- The host's own load of the world: 65 to 67 s before, 41 s after.
- The join's longest frame: 45 to 56 s before, 27 s after; joined 48 to 51 s after starting, against 73 to 89 s.

## Still slow

- Meshing the land round the joiner after the join (about 10 s here, behind the loading screen).
- The F6 far jump: about 20 s making land and 9 s meshing in one frame on the joiner, and on the host 9 to 19 s while it makes the land round a player who jumped or was moved far.
  Making the jump run over several frames behind its loading screen is the next step if wanted.

## Tests

- `tests/smoke_dam_spill_far.gd`: a far pool's spill is restored without making its land (3.6 s and its region made without the fix), its head read when first asked and on a mirror.
- `tests/smoke_coop_join_land.gd`: the snapshot's reach and the background queue, and drawing a far player makes none of its land (fails without the fix).
