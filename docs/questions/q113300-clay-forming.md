# Questions 113301 to 113302: clay laid piece by piece

From pull request 1133, slice 3 of [hands-on crafting](../roadmap/hands-on-crafting.md).

113301. **How near the gold line must clay be laid to count as on it?**
      Built: within 3 cm it is right, up to 8 cm off it is laid uneven and costs one loose place (question 109106), further away the click does nothing (`SNAP` and `OFF_MAX` in `scripts/entities/clay_move_models.gd`).
      A steady aim is never uneven by accident, and a click beside the work never spoils it.
      **As built until a playtest (Block's rule, 2026-12-24).**

113302. **How long does each click take?**
      Built: half of one held swing each for laying and smoothing (`ClayForm.seconds`), so a craft takes about as long as when the button was held.
      **As built until a playtest (Block's rule, 2026-12-24).**
