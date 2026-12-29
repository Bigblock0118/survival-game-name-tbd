# Questions 113500 to 113502: bird cliffs

Raised by building Kyle's answer to question 4956 (`docs/questions/q4950-coast-survival.md`) in pull request 1135.
These are first-draft tuning numbers for the nest ledges on sea cliffs.

113500. **How often should a high sea cliff have a nest ledge?**
        Built: where a second noise over `TidePools.LEDGE_CELL` (24 m) is above `LEDGE_FROM` (0.55), on cliffs at least `LEDGE_MIN_H` (7 m) over high water.
        **As built until a playtest (Block's rule, 2026-12-24).**

113501. **How far under the cliff's top should a ledge lie, and how deep should it run?**
        Built: `TidePools.LEDGE_DROP` is 3 m, within a rope ladder's 4 m reach, and `LEDGE_IN_M` is 2 m in from the face.
        **As built until a playtest (Block's rule, 2026-12-24).**

113502. **How thick should the gull nests lie on a ledge?**
        Built: `GenPlacement.LEDGE_NEST_CHANCE` is 0.12 of a ledge's columns.
        **As built until a playtest (Block's rule, 2026-12-24).**
