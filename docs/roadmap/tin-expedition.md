# The tin expedition

Part of the plan in `ROADMAP.md` (asked for by Block, 2026-12-28; owner: Block).
One of the five landmarks Block chose so that copper and bronze feel like ages of their own: "Bronze, tin expedition: a camp out on the far moor, with bronze as the trade good that makes villages grow."
Its first half, iron needing bronze, is pull request 1071.
Status: planned on branch `claude/tin-expedition`; no code yet.

## What is there today

- Tin lies only by the granite moors (`docs/design/granite-moor.md`, Kyle): the nearest is 2,000 to 5,000 blocks from the middle of the first map.
- A player pans it or runs a plank sluice, washes the sand down, and smelts five tin stones into one 0.5 kg ingot in a shaft furnace.
- Nothing in the world says where the moor is, and nothing stands there.
- Bands trade no bronze.

## Decided by Block (on cards, 2026-12-28)

- **How players learn where it is:** a camp's elder tells them.
  Once a player has cast copper and the camp likes them, its elder gives the direction and the days of walking, and it is noted in the player's journal.
  Nothing is marked on a map, which keeps to "no directional hints" (question 750): a person in the world says it, the game doesn't.
- **What the camp is:** an old tinners' camp the player repairs.
  A ruined turf hut and a silted washing trough stand by the moor's stream, and are mended into the player's own working camp.

## The old tinners' camp (proposed)

How Block's pick would be built; the details are suggestions until Block has seen the pictures.

- One stands on each granite moor, on level ground beside its stream or the nearest one to it, placed from the seed and laid as the land fills, as `Ruins` and `OldSites` are.
- **The hut:** a low, thick ring of turf on a stone footing with a door gap, its roof poles fallen in, a cold hearth inside.
  The walls stand high enough to roof again with the sod roof and pole pieces that exist, and a mended hut is a closed shelter like any other.
- **The trough:** a long wooden washing trough in the stream, choked with gravel and with boards missing.
  Clearing the gravel and laying new planks mends it.
  Mended, it works like the plank sluice (`Sluices`) but takes more gravel at a time and washes faster, so one trip can bring home enough tin for a set of tools.
- **The diggings:** a shallow, dug-over hollow beside the stream with heaps of washed gravel, which shows from a distance that people worked here.
- **What lies about:** a worn-out antler pick, a handful of tin sand, sometimes a lost piece of tin.
- Finding it writes a journal line and marks the maps carried, as old work sites do.
- Mending it and washing the first tin are goals for the bronze steps of the goals list.
- History it follows: Bronze Age tin in Cornwall and on Dartmoor was washed from stream gravel, dug with antler picks (Carnon valley, about 1600 BC), by people living in stone and turf huts on the moor.

## The elder's word (proposed)

- Its own small helper, called where a person of a band speaks; the walking traders (pull request 1070) leave one place for it, so a trader can say it as well.
- It names the nearest moor by compass word and by days of walking from where the elder stands, and what to look for: grey tors, heather, black sand in the streams.
- It never opens again once told; the journal keeps it.

## Bronze as a trade good (proposed)

- Bronze ingots and tools get worth in `data/trade.json`, well above copper.
- Bronze a band is given counts toward its growth, through the settlement growth code (pull request 1026) and not beside it.
- Both wait for pull requests 1026 and 1070 to be on `main`.

## Build order

1. Art: the hut, the trough silted and mended, and the diggings, shown to Block as pictures first.
2. The camp in the world, with its journal line, map sign and guide page.
3. Mending the trough, and working it.
4. The elder's word.
5. Bronze as a trade good and what it does for a camp's growth, after pull requests 1026 and 1070.

The camp changes what the seed makes beyond the first map, so step 2 takes a save version.
Every step works in co-op: the camp comes from the seed, and the trough's state is an entity run by the host.
