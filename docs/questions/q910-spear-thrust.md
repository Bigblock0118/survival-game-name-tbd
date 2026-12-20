# Questions 910 to 919

Raised by the spear thrust (asked for by Block, 2026-12-19: "Spears need a melee attack").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

910. **How far a thrust reaches, and how forgiving it is:** built as 4.5 m from the eye for both spears and 4.3 m for the leister and harpoon (`strike.reach_m` in `data/items.json`; every other strike reaches 3.5 m), and a thrust catches an animal it passes within 0.3 m of (`hunting.thrust_aim_m` in `data/animals.json`).
     Options: (a) **keep these** (recommended: a 2 m spear held at arm's length reaches about a metre past a club, and the slack makes a moving hare hittable without making a miss impossible); (b) longer, about 5 m, for the spears only; (c) less slack (0.15 m), so aim matters more.
     **Answered by Block (2026-12-20): (a), keep these: 4.5 m for spears, 4.3 m for the leister and harpoon, and 0.3 m of aim slack.**
911. **A running thrust:** built with the same damage standing or sprinting.
     Options: (a) **keep it the same** (recommended until a playtest says spears feel weak); (b) a sprinting thrust hits harder (for example 1.3×) but takes longer to recover from.
     **Answered by Block (2026-12-20): (b), a sprinting thrust hits harder (about 1.3x) but takes longer to recover from.** Built on branch `claude/project-thread-34lrra` (1.3 times the damage at 5.2 m/s or faster, 1.6 times the recovery; numbers are question 1011).
912. **Clubs and other strikes at the air:** only a thrusting tool swings at nothing; a club, throwing stick or bare hands still do nothing when no target is in reach, and need the crosshair on the animal.
     Options: (a) **give every strike the same small aim slack and a swing at the air** (recommended: the same "nothing happens" feel is what made the spear seem to have no attack); (b) leave clubs as they are.
     **Answered by Block (2026-12-20): (a), give every strike the same small aim slack and a swing at the air.** Built on branch `claude/project-thread-34lrra`.
