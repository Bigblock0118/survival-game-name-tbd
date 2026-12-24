# Questions 3290 to 3299: falls and sprains

Raised by building falls and sprains (`docs/design/falls.md`; Block put them first, questions 330 and 2400, and asked for fall damage on 2026-12-23).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3290. **How bad can a bad fall get: sprains only, or broken legs too?**
      Options: (a) sprains only, lasting longer the higher the fall, with broken bones and a splint as a later step (recommended: it matches the plan's sprain line and keeps the first draft small); (b) add a broken leg from about 7 m with a stick-and-cord splint now (a new item with art); (c) one fixed sprain of a few hours whatever the height.
      **Answered by Block (2026-12-23, on a card): (a), sprains that are worse for higher falls.**
      Built: a 5 m drop limps you about 3 game hours, a 10 m one about 36 (`falls.sprain_h`, at most `sprain_max_h`); the first draft sprained from 4 m, raised to 5 m with a chance while Block answers question 4050.
      Broken bones and a splint are not built; they would come as their own step.
3291. **What does willow bark do for a sprained ankle?**
      Options: (a) halves the limp while it acts; (b) takes the limp away while it acts (still no sprinting); (c) nothing, time heals it.
      **Answered by Block (2026-12-23, on a card): (c), nothing: time heals it.**
      Built: the remedies give back the health a fall costs, as for any harm, and leave the sprain alone.
3292. **Should lying snow, leaf bedding or boughs soften a fall, as water does?**
      Before this follow-up, only water softened a fall.
      Options: (a) deep lying snow softens it a little (about a metre of fall for each 30 cm of snow), bedding and boughs not; (b) snow, bedding, boughs and thatch all soften it a little; (c) only water (as built).
      Recommended: (a), since snow is the one soft landing the world makes by itself.
      **Answered by Block (2026-12-23): (b), snow, bedding, boughs and thatch all soften a fall a little.** First draft on main (pull request 635): snow depth, placed bedding, bough and thatch roof pieces; playtest the initial tuning.
3293. **Should animals take fall damage too?**
      Not built: animals don't fall far now, since their AI keeps to walkable ground.
      Driving game over a cliff was a real Stone Age hunt, and would sit beside the drive fences (`docs/design/herding.md`).
      Options: (a) yes, with the same table by height, and herds can be driven over an edge; (b) yes, but only an animal knocked off an edge; (c) no (as built).
      Recommended: (a) as its own step after the first draft has been played.
      **Answered by Block (2026-12-23, on a card): (a), animals take fall damage by the same table, and herds can be driven over an edge, as its own step after the first draft has been played.**
      Block asked for it to be built on 2026-12-23 ("begin work on each of those"): first draft on main (pull request 654) (`AnimalFalls`, `docs/design/falls.md`, questions 3680 to 3689).
      Built: the players' table read as a share of each species' health; a herd running in panic with its hunter close behind goes over an edge of any height and the rest of the herd follow; a lone animal leaps only a bank of 3 m or less; water softens an animal's fall the same way.
