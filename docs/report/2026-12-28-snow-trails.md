# Trails in the snow, and no grass through it (2026-12-28)

Pull request 1097, asked for by Kyle. Design: [snow-trails.md](../design/snow-trails.md).

- Walking presses a path into the raised snow layer, deeper each time, filled again by new snow and drift. Animals and dragged loads leave them too, and co-op players see each other's.
- A trodden path slows the player only by the snow left in it (Kyle, question 109702); breaking a new one is as slow as before.
- Footprints in snow lie at the bottom of the path.
- Tall grass is pressed down by thin snow and hidden from 20 cm, near and far; buried grass can't be pulled until it thaws.
- Snow hangs down steps of one block, so the dark strip of ground at their foot is gone (Kyle, on the preview: "can we do something about this").
- `SnowTrails`, `SnowTrailViews`, `Snow.fallen_cm`, `TallGrass.buried`; the snow layer's shader is split into shared includes.
- No save version change: old saves load with no trails.
- Tests: `tests/smoke_snow_trails.gd`.
- Pictures were rendered with the software renderer; the look still needs a real graphics card.
