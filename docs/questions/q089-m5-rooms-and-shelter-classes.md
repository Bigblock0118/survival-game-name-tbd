# Questions 89 and 90

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by M5 rooms and shelter classes (the first draft uses the provisional answer in brackets):

89. **Shelter warmth:** answered by Block (2026-12-17): **keep adding warmth for now, and change to a steadier inside temperature when seasons come.** The built bonuses stay (covered +0.5 °C, partial +2 °C, shelter up to +6 °C, solid shelter up to +9 °C, scaled by insulation; a fire inside adds 0.8 × its heat × insulation; a room warms over half a game hour and cools in a quarter hour); the numbers are first-draft tuning.
    When world generation phase 2 adds hot days, shelters change to evening out the inside air, so they also keep you cooler.
90. **Material insulation:** answered by Block (2026-12-17): **keep the values, make wall thickness count, and let daub lift wattle.** The built values stay (cut sod 0.75, earth 0.65–0.7, sand 0.55, stone 0.45, rubble 0.35, planks 0.5, bark panel 0.4, wattle and hurdle 0.2; solid shelter needs 0.55).
    Walls two blocks thick insulate more, which is how a stone house gets warm, and daub raises wattle once daub is built (M5 mudbrick, cob and daub).
    Built on main. `Shelters.wall_insulation` adds `thick_share` of the second block, capped at 1.
