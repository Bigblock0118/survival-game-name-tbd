# Questions 118401 to 118499

Raised by holding right click to eat (asked for by Block, 2026-12-28; pull request 1184, `docs/roadmap/code-review-fixes.md`).
See "Open questions" in `ROADMAP.md` for the rules.

118401. **How long between bites when right click stays held?**
      Block gave the hold itself, 0.4 to 0.5 s (built 0.45 s).
      Held on, the next one is eaten after 0.9 s (`data/survival.json` `eat_next_s`), twice the first hold, so a handful of berries goes down without a click each and a held button never empties a stack before you notice.
      **As built until a playtest (Block's rule, 2026-12-24).**
