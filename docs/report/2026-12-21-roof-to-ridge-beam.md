# Roofs reach the ridge beam (2026-12-21)

Asked for by Kyle, with a screenshot of a thatch roof ending short of its ridge beam.
Design: `docs/design/beams-and-roofs.md`; new question 1810.

- A covering beside a bare ridge beam (level with the roof's top pieces or one block up) is drawn on at its own pitch to the beam's middle, or against its side when it meets it.
- Two slopes meeting over the beam close the ridge and its gable ends, and the beam then counts as roof for rooms, rain, snow and insulation.
- No save change: existing roofs change as soon as they are drawn.
- Not changed: rafters still end at their own block's edge, and collision stays the beam's own boxes.
- Checks: `smoke_building_joins` (one side, both sides, a beam across, a beam under a climbing roof, every pitch and beam level, sealing).
  Before and after pictures were rendered with the game's renderer and light on lavapipe.
