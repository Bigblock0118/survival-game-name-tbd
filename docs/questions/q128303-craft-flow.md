# Questions 128304 to 128304

Raised by the crafting flow: nearby piles, tools taken out, craft another (asked for by Block, 2026-12-28; pull request 1283, `docs/roadmap/code-review-fixes.md`).
See "Open questions" in `ROADMAP.md` for the rules.

128304. **How long and how near does "Craft another" stay on offer?**
      Block gave the reach for materials, about 2.5 m (`data/recipes.json` `choices.near_piles_m`).
      The offer to make the same thing again stands for one game hour (`again_h`) at the same spot, within 1 m of where the last one was made (`again_m`).
      **As built until a playtest (Block's rule, 2026-12-24).**
