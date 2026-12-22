# Questions 670 to 679

Raised while building Block's recorded answers to questions 550, 551, 611, 612, 630 and 633 (branch `claude/project-thread-ogicun`, 2026-12-18).
See "Open questions" in `ROADMAP.md` for the rules.

670. **Clay pots wearing out over flames:** for the fireclay pot to "last longer over flames" (question 633), clay pots now wear too: a fired clay pot cracks after about 150 game hours over open flames (embers don't count), a fireclay pot after about 600 (hard-fired pots last a quarter longer, soft-fired ones a little over half as long; `flame_life_h` in `data/items.json`, `data/fire.json` "pot_wear").
     Before this, a clay pot never wore out.
     Options: (a) keep as built; (b) longer lives (say 300 h and 1200 h), so a clay pot lasts a season of daily cooking; (c) clay pots never wear, and the fireclay pot is better some other way (it heats faster).
     Recommended: (a) until a playtest, then tune the hours.
     **Answered by Block (2026-12-18): (a), keep as built** (150 h for a clay pot, 600 h for a fireclay pot) until a playtest, then tune the hours.
671. **How many bricks a hearth takes, and brick walls:** one fired fireclay brick (made from 3 fireclay) lays one 1 m square of brick hearth, the way one shale slab lays one square of paving.
     Options: (a) keep one brick a square; (b) a square takes 4 bricks, so a hearth is real work; (c) as (a), and bricks also stack into a full brick block for walls now, ready for the kiln of question 331.
     Recommended: (a) now, and settle walls when the updraft kiln is built.
     **Answered by Block (2026-12-18): (a), one brick lays one square for now;** brick walls are settled when the updraft kiln (question 331) is built.
     Brick walls settled by Block (2026-12-22, question 2031): laid in lime mortar now (`docs/questions/q2030-kiln-and-lime.md`).
