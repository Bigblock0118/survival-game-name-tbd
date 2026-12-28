# Question 105801

Raised by rain watering farm plots (asked for by Block, 2026-12-28; `docs/design/farming.md`, report `docs/report/2026-12-28-rain-watering.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

105801. **How much should rain water a plot?** Built: rain tops an open plot up to 55% moisture (the soil's ideal) and never past it; an hour of steady rain adds 5%, a downpour 9 to 10%, and it dries by half in 24 game hours like poured water (`data/soil.json` "rain_water" and farming `wet_half_h`).
      At 55% every crop reads as suited: the thirsty ones (nettle, wild leek, 60%) are close to their need, and barley (40%) is a little damp.
      Hand watering still matters in a dry spell, under a roof, and to push a plot higher.
      **As built until a playtest (Block's rule, 2026-12-24).**
