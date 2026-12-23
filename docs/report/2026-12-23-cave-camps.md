# Cave camps with paintings (2026-12-23)

Asked for by Kyle (2026-12-23: "can we add little camps in the caves? with cave paintings", "make them rare").
Branch `claude/project-thread-3nn6ec`, pull request 534.

## What the player sees

- Now and then a rock shelter on a steep hillside is deeper and taller than the rest, and people once camped under it; more rarely still a wide chamber deep in a limestone cave holds a camp, found by torchlight.
- Each camp has a cold hearth (its ashes still hold charcoal for paint), an old leaf bed under the rock, and a few things left lying: red ochre, paint, flakes, a scraper or bone awl, old bones; a deep camp also has a fat lamp, perhaps a bone needle and an antler tine.
- Two or three paintings in red ochre and charcoal are on the rock: hands blown round with ochre, a red deer herd, a wounded boar, a great bear, a figure carrying a torch into the dark.
- Standing in front of one copies it into the journal with a link to the guide page it hints at, like the rock carvings; walking into the camp notes "Came upon an old camp in a cave".
- The caves page of the field guide has a paragraph on them, with the deer painting's sketch.
- About one camp per four 512 m regions over six test seeds (question 2521); the test world's first 1024 m has one.

## How it works

- `docs/design/cave-camps.md`: `CaveCamps` (`scripts/world/cave_camps.gd`), numbers, loot and motifs in `data/discovery.json` "cave_camps".
- `Caves.layout` cuts a region's first rock shelter bigger when the region rolls a camp, and lists it and the chambers far along main passages as `rooms`.
- `CaveCamps.place_region` picks the rooms that get a camp and finds the hearth, bed and painted faces from the column data's cave spans and a few generated blocks (no chunk is filled), in a frame of its own in a region made in the background (about 2 to 5 ms).
- The paintings are carving sites with style "cave"; a painting's face needs rock overhead in front of it, which an outcrop carving's face never has, so the two never share a block whichever is found first.
- Save version 49 (generation changes: bigger shelters and new generated entities); `tests/golden/generation.txt` written again.

## Tested

- `tests/smoke_cave_camps.gd`: the camp is rare, its hearth on the floor under rock with charcoal, loot on the floor, the leaf bed laid, its paintings on whole rock with open air in front and their decals, sketches and guide pages, journal copying and the camp note, a dug block spoiling a painting, outcrop carvings and paintings keeping their own drawings.
- Pictures rendered with the game's own renderer (lavapipe) for Kyle, of a shelter camp and a deep one.

## Left

- Kyle's answers to questions 2520 to 2523 (`docs/questions/q2520-cave-camps.md`).
- The look on a real graphics card.
