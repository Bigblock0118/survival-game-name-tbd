# Jellyfish are hard to see (2026-12-28)

Asked for by Kyle, with a picture of a moon jellyfish swarm standing out bright white on the sea: "way too easy to see them in the water".

- Three causes: a falling tide left them hanging just over the surface, the sea was drawn over or under them depending on draw order, and their stacked see-through boxes added up to solid white.
- Their clear parts now have their own shader (`scripts/entities/jelly.gdshader`), fading by the water over them when seen from the air; under water they are clear bells.
- Every sea swimmer that isn't on the bed, surfacing or cruising stays at least 0.4 m under the tide's surface (`FishHabits.sink_with_tide`), which also stops fish hanging over a falling tide.
- Both kinds are covered, the moon jellyfish and the lion's mane. Stings are unchanged.
- No save version change.
- Checks: `smoke_sea_dangers` (`_look`) and `smoke_sea_animals` (`_sinking`).
