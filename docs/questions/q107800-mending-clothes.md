# Questions 107801 to 107899

Raised by clothing mending (asked for by Block, 2026-12-28; pull request 1078, `docs/roadmap/hud-and-equipment.md`, `scripts/gameplay/mending.gd`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

107801. **How should worn clothes get mended?**
      Asked on a card: "Choose how worn clothes get mended".
      **Answered by Block (2026-12-28, on a card): "Awl and patch, wears a bit".** With an awl and sinew or cord, a matching patch (hide scrap, fur, fibre) restores most wear in the hands; each mend lowers the piece's best condition a little.

107802. **How much lost condition should one mend restore?**
      As built in `Mending.RESTORE_SHARE`: 75% of the lost condition up to the garment's lowered best condition.
      **As built until a playtest (Block's rule, 2026-12-24).**

107803. **How much best condition should each mend cost, and what is the floor?**
      As built in `Mending.MAX_COND_LOSS` and `Mending.MIN_MAX_COND`: each mend lowers the optional `max_cond` stack field by 5% (0.05), down to a floor of 25% (0.25), after which the garment cannot be mended again.
      **As built until a playtest (Block's rule, 2026-12-24).**

107804. **How much patch, thread and awl wear should each mend cost?**
      As built in `Mending`: 1 matching patch, 1 length of thread (`sinew`, `cordage`, `thread` or `twine`), and 2 uses of awl wear (`bone_awl`, `antler_awl` or `copper_awl`), with a 3.0 s rate limit (`Mending.SECONDS`).
      **As built until a playtest (Block's rule, 2026-12-24).**
