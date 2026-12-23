# Co-op: a shorter join (2026-12-23)

Asked for by Kyle: "shorten the join".
His join frame was 74 s on High (71 s the run before), after a start that had already made a world of its own.

## Where the time went

A game that joins made everything twice: at its start a whole default world (regions round the start, the ring ahead, ground meshes, entity tiles), which the host's snapshot then replaced, and at the join the host's world, plus the ring of regions a host makes ahead of its players (`ready_regions`, land kept + 128 m), which a client never needed at once.

## What changed

- `WorldStart.world`, when joining: the first world is made with only the start's own region (`keep_m` 1 m while it is generated), `ready_regions`, the first ground meshes and the entity tiles are skipped, and the chunk renderer is off until the host's world is in.
- `main._on_net_joined`: turns the renderer on and draws the host's land; it no longer calls `_ready_regions` (the snapshot's `near` already made the land kept round the player).

## Measured here (4 cores, host and joiner on the same machine, headless)

- Client start to in the game: about 97 s before, 53 s now.
- The join frame (the one that can drop the link): 42 to 47 s before, 27.5 to 32 s now (32 s after main's 320-block-tall world was merged in).

## Not done yet

- Not run on Kyle's PC or over a real two-PC join.
- The join is still one long frame for the game's own code (the loading screen draws from inside it, `LoadProgress`, so the bar moves; the join now follows the stages "host", "ground" and "views").
  Most of what is left is `VoxelWorld.generate` making the regions kept round the player.
- A client that walks to a region it has not made still makes it in one frame, as before.
