# The sea after a long jump (2026-12-25)

Kyle, 2026-12-25: "when i tp to the ocean just the water texture freezes not the hit box".

## Cause

The water shader reads the flow map (`ChunkRenderer`) for the current, the tide's share, the salt and where the sea's waves stand.
While playing it is rebuilt a little each frame from the frame's shared background budget.
After an F6 jump to the sea the new land took that budget, so the map got about 0.2 ms a frame; a map over sea needs about 0.7 s of work, so it took a minute or more.
Until then the sea at the new place lay outside the old map and was drawn as still fresh water: no swell, no tide and no white caps, while swimming, boats and the tide (`SeaWaves.height`, `Sea.tide_m`) went on as usual.

## Change

`ChunkRenderer.build_all_now` (a load, a join and the F6 jumps, all behind the loading screen) also builds the flow map at once when its focus lies outside the built one.
That costs about 0.4 to 0.7 s on the loading screen.
No save change.

## Tests

New found step `smoke_flow_after_jump`: fails without the change, passes with it.
