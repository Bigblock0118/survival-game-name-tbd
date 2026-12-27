# A co-op client gives back far land

Question 93001, answered by Block on 2026-12-27 on a card: (b), the land's data only, first, in its own pull request; far things are not let go yet.
Step 7 of `docs/roadmap/memory-release.md`; design in `docs/design/regions-on-demand.md` and `docs/design/coop.md`.
First draft on branch `claude/project-thread-7izv52` (pull request 963).

## What grew

A joined client's tick stepped nothing far (`ReplicaAuthority.tick`), so it kept every column it had filled, with its blocks and its column data, for as long as it played.
The host has dropped, packed and stowed far land since questions 1602 and 91008.

## What changed

- `ReplicaAuthority._make_land_ahead`, which runs once the client has the host's world (`land_ahead`), now also drops filled columns no player changed (`VoxelWorld.unload_far`) and checks far regions to stow (`FarLand.check`) every `UNLOAD_INTERVAL`, and packs far column data (`VoxelWorld.pack_far`) and stows a little of a far region (`FarLand.step`) each frame, from the shared frame budget.
- It goes by every player the client knows of (`_known_points`: its own player and each player's position the host sends), so land round another player stays, and drawing or hearing that player never fills or takes back land over and over.
- All of it is the seed's alone, so it comes back exactly and needs nothing from the host.
  A chunk the host sent is marked changed on the client (`net_take_chunk`), so it is never dropped; a host change in land that was given back waits in `VoxelWorld.net_late` and is written when the column fills again, as it already was for land the client never made.
- The client's generated entities all stay: FarLand stows only the seed copies of entities that FarEntities let go, and a client lets none go.
- `ReplicaAuthority.far_land` (on) lets a test turn it off.
- No save version change: nothing saved changes, and the host is unchanged.

## Numbers

A headless probe (outside the repository): a client world of the full map span, keep distance 352 m, the player moved 4,000 blocks east at 20 m/s, columns within 192 m filled as the chunk renderer would, static memory every 500 blocks; no entity views, so the real game holds more.

| | after 1,000 blocks | after 2,000 | after 4,000 | filled columns at the end |
| --- | --- | --- | --- | --- |
| before (far land off) | +247 MB | +545 MB | +1,083 MB | 8,160 |
| after (far land on) | +195 MB | +339 MB | +637 MB | 755 |

So about 270 MB for every 1,000 blocks became about 160 MB.
What still grows is the client's generated entities and their seed copies (240,000 entities after 4,000 blocks, the same in both runs), which option (a) of question 93001 would let go; it is not built and not asked for yet.

## Tests

`tests/smoke_coop_far_land.gd` (a found step): a joined client's player walks far off; its far columns are dropped except the one the host changed, its far regions are stowed in a file and the rest of their column data packed, its generated things stay exactly as they were, a host change made meanwhile waits and is written when the land comes back, and the land comes back exactly; with `far_land` off nothing is given back.
