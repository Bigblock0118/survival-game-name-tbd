# Rafts, hide boats and finding the way at sea (2026-12-24)

Asked for by Kyle (ideas 1 and 10 of the ocean list): a log raft first, then a hide-covered boat that carries more and handles rougher water, and finding your way at sea by landmarks and stars, with islands marked on maps.
Agent: Claude Code, branch `claude/project-thread-w5onr1`, built on pull request 643 (canoes riding the waves).

## Built

- Boats generalised: every container item with a `boat` block is a boat with its own numbers; seats for a crew (steerer at the stern, crew in front paddling to add speed, the steering passing on), all aboard thrown out by a roll (`Canoes`).
- The log raft, lashed log by log with rope where the logs lie (`Rafts`, `RaftMeshes`).
- The hide boat, worked in steps from a pole, set down and taken up, its hides soaking afloat and greased again with fat (`HideBoats`, `HideBoatMeshes`, recipe `hide_boat`).
- The turning sky: a still star over north at the stars' latitude, the Plough and the W turning round it, read with I, as is the sun's side of the sky (`SkyLight.star_*`, `SkyReading`, `sky.gdshader`).
- Coasts and islands seen from a boat drawn on the live map out to each tier's sea sight, spread over frames (`SeaSighting`).
- Field guide pages "Rafts and hide boats" and "Finding the way"; icons for both boats.

## Tests

- New smoke steps `smoke_boats`, `smoke_star_sky` and `smoke_sea_sighting`; `smoke_canoes` and `smoke_sea_waves` still pass.

## Not done

- The look in the game on a graphics card (the stars, both boats on the water).
- Old bark maps showing islands (waits for pull request 627).
- Open questions 4900 to 4908.
