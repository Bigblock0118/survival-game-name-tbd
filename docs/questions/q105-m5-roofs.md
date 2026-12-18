# Questions 105 and 106

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by M5 roofs:

105. **Covering amounts:** answered by Block (2026-12-18): **one block still takes 2 coverings, and laying extra layers on a roof block raises its insulation, up to a cap.** **Built (first draft, branch `claude/project-thread-98aih8`):** the same covering right-clicked onto the top of a covered roof piece lays an extra layer (`Roofs.add_layer`, kept under the block's `layers` data), each adding `layer_bonus` (0.12) of its insulation up to `max_layers` (3) extra layers (data/survival.json "shelter" "roof_layers"); a swing takes the top layer off first.
     The numbers are first-draft tuning.
106. **Grass thatch:** answered by Block (2026-12-18): **grass thatch is worse than reed both ways:** it insulates less than reed now, and once roofs wear with the weather it rots and leaks sooner.
     **Built (first draft, same branch):** a covering's `by_material` in data/items.json scales a piece by what it is made of: grass thatch keeps 0.75 of reed's insulation (`Roofs.insulation_mult`), and `wear_mult` 2.0 is kept for roof wear in the weather, which is not built yet.
