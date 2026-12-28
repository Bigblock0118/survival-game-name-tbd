# Co-op: the host no longer freezes when a joined player turns up in far land (2026-12-28)

From Block's co-op playtest of test build 6: when Kyle used the F6 jump to the sea, Block's hosting game froze for 9 to 19 s.
Measured with a host and a joiner run in the cloud on Block's World 18 (save 102), on build 6 with pull request 1047 and this branch's commits.

## What was slow

- The host took a joined player's new place at once (`NetSession._c_move`), and its next tick read the land round it: survival, trails and the region check made the regions there and filled their columns in one frame (9.3 s, then 19 s).
- A join into land the host hadn't made (a new player's spawn far from the host, or a returning player where they left) did the same right after the join.
- A host that loads a saved world started hosting before the load, and the load brought the save's other players back into play (`NetSync.park_absent` ran too early): their survival meters ran while they were away, the land round them was made at once (10 s and 13 s frames while World 18 loaded, for a player left 1.2 km from the host), and a returning player whose name was still in play got a second character.

## What changed

- `Arrivals` (`scripts/net/arrivals.gd`) holds a joined player's move into land not made where the host last had them, and the host's tick makes that land in the background, nearest first; `Arrivals.step` fills the columns round the new place on the worker threads and then takes the move (after 90 s it is taken anyway).
- `NetSession._take_hello` (the body of `_c_hello`) keeps a hello whose player would stand in land not made and answers it once that land is made.
- `main._start_world` sets the save's absent players aside after the load when hosting.

No save version change and no protocol change.

## Measured (cloud, 4 cores)

- A joiner's F6 jump to the sea: the host's longest frame round it went from 9 to 19 s to under 0.6 s; the jumper shows at their old place for 25 to 30 s while the land is made.
- A new player joining at the spawn, 1.5 km from the host: the hello waited 7.6 s, and the host's longest frame round the join was 0.5 s (a 9.3 s frame before).
- The host's load of World 18: the 10 s and 13 s frames for the absent player are gone, and the save's absent players stay aside until they join.

## Still slow

- The jumper's own game still makes and meshes the land round the new place behind its loading screen (about 30 s here).
- While held, the jumper's requests are judged where the host last had them and the others see them there.
