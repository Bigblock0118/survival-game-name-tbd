# Questions 1870 to 1871

Raised while building one shared "something there already" list for placed things (`PlacedThings`; Block, question 1651, 2026-12-21; `docs/design/near-checks.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1870. **Should workpieces and traps ask the shared list too?** Every set-down that had its own list of neighbours now asks the shared one with its own radius.
      Two never had such a list and still don't: a workpiece keeps only its gap from other workpieces, because it is set on a loom or a slab on purpose, and a trap goes on a log, in water or over a pit by its own rules (it is refused only on top of storage).
      So a snare can still be set right beside a fire or a beehive, and a workpiece beside a mortar.
      Options: (a) **leave them as they are** (recommended: both are set onto other things on purpose, and the shared list would need exceptions for each); (b) traps ask the shared list too, at about 0.5 m; (c) both, with a workpiece allowed onto a loom or a slab.
      **Answered by Block (2026-12-22, on a card): (a) leave them as they are: workpieces and traps keep their own placing rules.**

1871. **One radius for everything, or each its own?** Each set-down kept its own radius, from 0.3 m for a light to 1.2 m for a sluice.
      So whether two things can stand 0.8 m apart depends on which went down first: a mortar (0.6 m) can go down 0.8 m from a mill, but a mill (1.0 m) can't go down 0.8 m from a mortar.
      Options: (a) **keep each its own radius for now** (recommended: they follow the size of what is set down, and nothing has looked wrong in play); (b) measure from both sizes (the new thing's radius plus the one already there), so the answer is the same either way round.
      **Answered by Block (2026-12-22, on a card): (a) each set-down keeps its own radius for now.**
