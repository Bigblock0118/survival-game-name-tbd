# Co-op: the joiner drew its own world's ground in the host's world (2026-12-22)

Asked for by Kyle: "in coop my game blocks are not synced right", wrong from the moment he joined Block's game (both on main `921bce1d`).
His screenshot showed slabs of grass and earth a chunk wide hanging in the air, and plants standing over ground that was not there.

## What was wrong

A game that joins a host first starts a world of its own, from the default seed, and draws the ground round its start.
The host's snapshot then makes the host's world over it (`SaveSystem.apply_snapshot` calls `VoxelWorld.generate` when the seed differs; every world made on the start screen has a random seed).
`generate` marked only the chunks that exist in the new world as changed, and a new world has few chunks until its columns are filled.
`ChunkRenderer` kept every other chunk as "meshed and current", so the first world's ground stayed on screen.
The blocks themselves were right: a host and a joiner started here on `921bce1d` had the same blocks in all 169 columns round the start, and the same entities near it.
With different seeds, 779 of the joiner's 850 chunk meshes were still the first world's 60 s after joining.
The smoke test's co-op client starts from the host's seed, so it never made the world again.

## What changed

- `VoxelWorld.times_made` counts how often the world was made from a seed (`generate` adds one, and bumps `edit_count` so snow cover looks again).
- `ChunkRenderer._check_world` (start of `_process_step`, `build_all_now` and `flush`): when it changed, every chunk mesh and piece goes, the queues are cleared, what is in range is queued again, and a chunk still with the mesh workers is meshed again when it comes back (`_old_flight`).
- `TallGrassView` drops every column it drew and looks again.
- `main._on_net_joined` makes the land round the player and draws it as a load does (`_ready_regions`, `renderer.build_all_now`, `views.build_near_now`) before the loading screen goes.

## Checked

- Host and joiner here with different seeds: 0 of 850 meshes left from the first world (779 before), blocks and near entities the same on both.
- New smoke check in the co-op step: a world made again from another seed keeps none of the first world's ground drawn; it fails without the renderer change (149 of 149 left).

## The join freeze (Kyle: "yes change that")

Joining freezes the joiner for as long as making a world takes, in one frame: 40 s in Kyle's log, 45 s here with the host on the same 4 cores, against the 60 s `LINK_WAIT_MS`.
The time is `VoxelWorld.generate` making the regions round the player.

- A link now waits `NetSession.JOIN_WAIT_MS` (300 s) while the client makes the host's world, on both sides; the host goes back to 60 s at the client's first `_c_move`, the client when the world is in.
- The client makes the land round where the host has its player (`SaveSystem.apply_snapshot(..., near)`), not round the map's start and then again round the player.

## Still open

- The freeze itself is as long as before when the player joins near the map's start: the loading screen is up, but the window does not answer.
  Making the host's world over frames, and not making a default world first that is thrown away, would shorten it; neither is done here.
