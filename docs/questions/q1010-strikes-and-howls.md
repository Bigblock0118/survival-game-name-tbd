# Questions 1010 to 1019

Raised by building Block's 2026-12-20 answers on strikes and howls (questions 911, 912 and 794).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1010. **Whether the aim slack spares kept animals:** every strike now catches an animal within 0.3 m of the look line when it is nearer than what the crosshair is on (question 912), so a left click with bare hands or a club at the ground right beside a penned goat or a dog can hit it instead.
      Options: (a) **spare kept animals from the slack** (recommended: they are still hit with the crosshair on them, but never by a near miss while working beside them); (b) keep it the same for every animal, as built.
     **Answered by Block (2026-12-21): (a), spare kept animals from the aim slack: they are hit only with the crosshair on them, never by a near miss. NEEDS CODE.**
     **Built (2026-12-21, branch `claude/project-thread-3k891c`): `Thrust.find` gives kept animals no aim slack.**
1011. **The sprint thrust's numbers:** built as 1.3 times the damage when the player moves at 5.2 m/s or faster (walking is 4.3, sprinting 6.8, so a sprint slowed by a heavy load may not count), and 1.6 times the swing's time to recover (about 1.4 s instead of 0.9 s with a quality-50 wooden spear); only spears, the leister and the harpoon get it.
      Options: (a) **keep these** (recommended until a playtest); (b) a longer recovery, twice the swing; (c) any sprint counts, whatever the load.
     **Answered by Block (2026-12-21): (a), keep the sprint thrust numbers until a playtest.**
1012. **How rare the far-off howls are now:** built as 0.25 a minute (was 0.4), only in the first 3 game hours of a wolf night (21:00 to midnight, about 6 real minutes), so about one or two howls on a wolf night.
      Options: (a) **keep these** (recommended, and tune after a playtest); (b) rarer still, one at most a night; (c) the first 2 hours only.
     **Answered by Block (2026-12-21): (a), keep the howl numbers and tune after a playtest.**
