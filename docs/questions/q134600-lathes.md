# Questions 134601 to 134699

Raised by automation step 3's fifth slice, the lathes (Block, questions 100807, 101906 and 101912, and the card of 2026-12-30 "Build it as planned"; pull request 1346, `docs/roadmap/automation.md`, `docs/design/lathes.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

134601. **How many strokes turning saves:** the `hits` of the turned recipes in `data/recipes/lathe.json`.
      Built at about 60% of the hand recipes' strokes together (32 against 50 for the five with counted strokes), each fewer than by hand; the bowl, haft and spindle stick, carved to an outline by hand, take 4 to 8.
      **As built until a playtest (Block's rule, 2026-12-24).**
134602. **How much better turned work is:** the turned recipes' `surfaces` in `data/recipes/lathe.json`.
      Built at ×1.08 on the pole lathe and ×1.05 on the powered lathe, inside the 0.6 to 1.1 limit on process changes, so a lathe gives "a small quality gain" (question 101912) and the hand still pays off on the pole lathe over the machine.
      **As built until a playtest (Block's rule, 2026-12-24).**
134603. **How much power the powered lathe takes:** `min_w` and `max_w` in `data/survival.json` `machines.lathe`.
      Built at 30 W to turn at all and up to 400 W, so a walked treadwheel turns it slowly and it stays inside a wooden run.
      **As built until a playtest (Block's rule, 2026-12-24).**
134604. **How much work a turned piece takes:** `kj_per_stroke` in `machines.lathe`.
      Built at 2.5 kJ for each stroke the recipe takes on the pole lathe, so a bowl (8 strokes) takes 20 kJ, about three minutes of game time at 100 W.
      **As built until a playtest (Block's rule, 2026-12-24).**
134605. **How fast the slide-rest chisel wears, and what the lathe holds:** `wear_per_stroke`, `hopper` and `extra_slot` in `machines.lathe`.
      Built at 0.5 wear a stroke (a copper chisel of 500 durability turns about 125 bowls before it is re-edged, fewer at low quality), 16 blanks in the rack and 16 of what the recipe adds in the extra slot.
      **As built until a playtest (Block's rule, 2026-12-24).**
134606. **How much work putting them up takes:** the stages of `pole_lathe` and `power_lathe` in `data/recipes/lathe.json` and their groups in `data/hand_moves/machines.json`.
      Built at 23 marks over 4 stages for the pole lathe and 24 over 4 for the powered lathe, near the grindstone's.
      **As built until a playtest (Block's rule, 2026-12-24).**
