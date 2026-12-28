# Questions 112701 to 112702: hides and clothes by hand

From pull request 1127, slice 2 of [hands-on crafting](../roadmap/hands-on-crafting.md).

112701. **How long may a scraper rest on a clean patch before it counts as a stroke too many?**
      Built: 0.8 s (`OVER_S` in `scripts/player/player.gd`); the first such stroke only warns and the next wears the patch thin, at the cost of one loose place (question 109106), so sweeping across clean patches never does harm.
      **As built until a playtest (Block's rule, 2026-12-24).**

112702. **How near a mark should the aim have to pass on a big hide?**
      Built: about two thirds of the way to the next mark as elsewhere (question 109107), but up to 34 cm instead of 12 (`HandMoveModels.HIDE_SNAP`), because the patches of a deer or walrus hide are that much larger.
      **As built until a playtest (Block's rule, 2026-12-24).**
