# Questions 4050 to 4059: how often falls hurt and sprain

Raised by Block's playtest note "spraining ankles and fall damage occurs too often" (2026-12-24; `docs/design/falls.md`, questions 3290 to 3299).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4050. **How high should a fall be before it hurts, and before it sprains the ankle?**
      Found first: running or jumping down a slope counted the whole hillside passed over as one fall (sprinting down a 45 degree hill read as 5 to 6 m and sprained every time).
      That is fixed as a bug in the same branch: a fall now counts no more than you were above the ground under you.
      What is left is tuning: the first draft hurt from 3 m (a jump off two blocks is 3.2 m from the top of the jump) and sprained every fall from 4 m.
      Options: (a) harm from 3.5 m, sprains from 5 m, and a sprain only a chance at first, half the time at 5 m rising to every time from 8 m; (b) higher still: harm from 4 m, sprains from 6 m, every time; (c) keep 3 m and 4 m, every time, with only the slope fix.
      Recommended: (a), since a jump off two blocks then costs nothing, and a drop just high enough to sprain often doesn't, while high falls stay as dangerous as before (6 m and up unchanged).
      Built meanwhile: (a), first draft on branch `claude/project-thread-co3fm9` (`falls.harm_m`, `sprain_from_m`, `sprain_h`, `sprain_chance` in `data/survival.json`).
      Animals read the same harm table (question 3293), so their 4 to 5 m falls hurt a little less too.
