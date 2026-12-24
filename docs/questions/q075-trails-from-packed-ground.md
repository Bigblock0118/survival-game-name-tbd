# Questions 75 to 78, 85 to 88

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by trails from packed ground (asked for by Block; the first draft uses the provisional answer in brackets):

75. **Trail numbers:** answered by Block (2026-12-17): **slower, closer to real:** about double each stage, trodden after 5 passes, bare after 50 and packed after 300, so packed paths only form on routes used for weeks.
    The wear cap (built at 300) has to rise above the packed stage.
    Not applied yet: `data/plants.json` "trails" still has 3, 20 and 150; fading (1 a game day) and walker weights (player 1, wolf 0.4, hare 0.1, grouse 0.05) are unchanged.
76. **Game trails:** answered by Block (2026-12-17): **both habitual routes and old trails.** Animals travel between water, food and cover along favourite routes, so game trails form during play, and world generation lays down old game trails to water from the start, so trails show where to set snares from day 1.
    Built on main. Animals favour worn routes and old game trails lead to water.
77. **What packed earth does:** answered by Block (2026-12-17): **faster walking now, mud later.** Walking on a trail is a bit faster than on grass and much faster than through tall grass; once weather exists, packed ground turns muddy and holds puddles; M5's deliberate tamping makes the same `packed_earth` block.
    Walking speed is built on main (`Trails.ground_speed`). Mud and puddles are separate follow-ups.
78. **Other ground:** answered by Block (2026-12-17): **yes to both.** Sand and snow show footprints that fade, clay packs hard, and gravel doesn't wear; walkers also flatten wild plant patches and seedlings, not only tall grass.
    Built (first draft, `Trails`) for sand tracks, clay, gravel and trampled plant patches; snow footprints came with the animal tracks (question 2214, `Footprints`).
85. **Sleeping in co-op:** answered by Block (2026-12-17): **everyone connected has to sleep.** Time runs faster only while every connected player sleeps (as built, the M3 rule); one player awake keeps the night at normal speed.
86. **A player who leaves:** answered by Block (2026-12-17): **their items are kept with them.** A player who leaves is set aside with everything they carry and gets it back when they rejoin (as built); nothing drops.
87. **Joining:** answered by Block (2026-12-17): **no password for the playtest.** Players join by address and a name, and the name is their identity (as built).
    A host password can come later, when the game could be joined by strangers.
88. **Host pause:** answered by Block (2026-12-17): **yes, the host can pause everyone.** A pause in the host's Esc menu stops the world for all players and shows them a paused notice.
    Built (first draft, `NetSession.set_world_paused`).
