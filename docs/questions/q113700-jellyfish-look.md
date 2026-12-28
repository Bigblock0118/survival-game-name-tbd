# Questions 113701 to 113799

Raised by making jellyfish hard to see (asked for by Kyle, 2026-12-28; pull request 1109, `docs/design/sea-dangers.md`).
They were numbered from 110901 in pull request 1109 and renumbered from pull request 1137, which carries it to main.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

113701. **How faint are jellyfish seen from above the water?**
      Built: the surface lets 35% of a bell through (`through` in `scripts/entities/jelly.gdshader`) and each metre of water after it takes about 60% of what is left (`fade_per_m` 0.9), so one just under the surface is a faint smudge and one 1.5 m down can't be seen.
      The lion's mane stings hard, so it shows a little more than the moon jellyfish.
      **As built until a playtest (Block's rule, 2026-12-24).**

113702. **How far under the surface do sea swimmers keep as the tide falls?**
      Built: 0.4 m (`FishHabits.UNDER_M`), or half way down thinner water.
      **As built until a playtest (Block's rule, 2026-12-24).**
