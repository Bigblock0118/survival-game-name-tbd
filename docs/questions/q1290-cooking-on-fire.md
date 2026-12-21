# Questions 1290 to 1299

Raised by drawing food where it cooks on a fire (asked for by Block, 2026-12-20: "When cooking on a firepit all food models should display either on a spit or on the stones around it").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1290. **Which foods hang on the spit:** built as raw fish and meat (`cook_on_spit` in `data/fire.json`); roots, flatbread dough, shellfish, grubs and eggs lie on the ring stones.
      Options: (a) **as built** (recommended: what was skewered over a fire; the small things would fall off a spit); (b) roots on the spit too; (c) eggs and shellfish pushed into the embers instead of on the stones.
     **Answered by Block (2026-12-21): (a), only raw fish and meat hang on the spit; the rest lie on the ring stones.**
1291. **Where the spit comes from:** built as a look only: the spit and its two forked sticks appear when fish or meat goes on the fire and go when it comes off, and cost nothing.
      Options: (a) **leave it free** (recommended: a spit is a green stick, and cooking already needs a fire); (b) make the spit a placed piece crafted from a pole and two sticks, and without it fish and meat cook on the stones, slower.
     **Answered by Block (2026-12-21): (a), leave the spit free (just a look, no crafting).**
1292. **Food left on the fire after it is cooked:** built as now: cooked food waits on the fire as long as you like (it keeps spoiling at the fire's warmth), and looks cooked.
      Options: (a) **leave it** (recommended for now); (b) it chars after a while (like a digging stick left in the embers), drawn darker, and is worth less.
     **Answered by Block (2026-12-21): (b), cooked food left on the fire chars after a while (like a digging stick left in the embers), is drawn darker, and is worth less. NEEDS CODE + ART (charred look).**
     **Built (2026-12-21): cooked food chars 15 game minutes after it is cooked while the fire burns (`Fires._char_step`, `char_food_minutes` and `char_food_q_mult` in `data/fire.json`): quality drops to 40%, drawn near black (`CookViews.CHAR`); see "Fire" in `docs/design/fire.md`.**
