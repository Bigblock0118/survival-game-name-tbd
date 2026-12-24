# Store rooms that keep food longer (2026-12-24)

Asked for by Kyle: "food spoiling add store rooms and stuff to keep food longer".
Branch `claude/project-thread-loj2lg` (pull request 739).

What was there already: lidded and pitch-sealed bark boxes, bark- and grass-lined storage pits, vinegar and brine jars, the raised food cache that raiders can't reach, cellars (a sealed room 5 m down), caves, limewashed rooms, drying racks and smokehouses.
What was missing was anything between a basket in the hut and a 5 m cellar.

What the player sees:
- Any closed room with no open gaps and no fire or embers in it is a store room.
- Food stored inside keeps close to the day's average warmth, so a warm afternoon doesn't reach it; earth, sod and stone walls do this best.
- A floor dug down into the ground, like a pit house or a store cut into a hillside, keeps it nearer the deep ground's cool, more the deeper it goes, up to a full cellar at 5 m.
- Foxes and wolves seldom get into a store room or a cellar (0.15 as often as into the same store outside).
- Pointing at a store in one says "In a store room: food keeps at about X now (outside Y)", or that a fire inside stops it; the Tab Surroundings panel says whether the room is a store room or what it still needs.
- Wild animals never spawn, appear with their herd or pick a bed inside a closed room (Kyle: "make sure the animals dont just spawn in the store room"); before, a herd member placed beside a leader could land on the floor of a hut.
- A new "Store rooms" page in the field guide's Building chapter, linked from the shelter, cellar and food pages.

How it works: `StoreRooms` judges the room from `Shelters.room_at` and `Cellars.check`, caches the answer for every block of the room until a block changes, and checks for a lit fire inside each time.
`Storage.keep_place` and `keep_air_c` use it, so food and souring milk in placed storage both follow it, and `Raiders.hour_chance` multiplies by its raid share.
Numbers are in `data/survival.json` "shelter" "store_room" (first draft).
No save change.

Tested: `tests/smoke_store_rooms.gd` (19 checks: a shallow dug room is a store room and not a cellar, it keeps acorns longer than the open, raiders, the target box and Surroundings lines, a fire inside and a gap to the sky stop it, a deep room stays a cellar, the guide page, no pack member spawned inside), with the animal, raider and herding steps, the cellar, dairy and guide steps also passing.

Left open (questions 4300 to 4305): whether a fire warms food stored beside it, damp and dry stores, mice and rats, snow and ice stores, a raised granary, and the numbers.
