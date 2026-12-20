# Questions 1130 to 1139

Raised by Block's ask "Firepits should spread to tall grass" (2026-12-20).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1130. **Should a campfire in its pit spread fire to tall grass beside it?**
      Kyle decided (2026-12-18, question 521) that a normal fire pit never spreads fire, and that a spreading fire starts only from a lit torch held to something flammable (or lightning).
      Block asked (2026-12-20) that fire pits spread to tall grass.
      Changing Kyle's recorded decision needs both developers to agree, so Block chose to keep pits safe for now and record both views here; nothing is built, and the game keeps Kyle's rule.
      Views: (a) Kyle: a pit never spreads; (b) Block: a burning pit can set the tall grass next to it alight.
      If both agree to (b), a first draft that builds on `FireSpread` without a second spread system (not built, a suggestion only):
      - Only a campfire on kindling or fuel (`Fires.FLAMING`) sparks, and only into tall grass, not into pieces, woodpiles or trees; furnaces and fires on a paved or brick hearth don't (`Fires.on_hearth`).
      - It rolls in the same spread job as wild fires (`FireSpread.step_all` and `_spread_from`), as a weak source with a short reach (about 1.2 m, so only the stands right next to the pit), with the usual dryness (season, `Weather.ground_wet`, none in rain or snow) and wind.
        As a first number, uncleared dry summer grass all round a pit would catch in about 45 game minutes on average, about twice as long in spring, rarely in winter.
      - Fair warning: when a pit first reaches flames with dry grass in reach, players within 12 m are told to pull or cut the grass in a ring round it, and nothing catches for its first 5 game minutes of flames; when a spark does catch, they are told at once.
      - A cleared ring stops it: the pit's own stand is already flattened when the fire is laid (`FireSpread.clear_under`), and pulled or cut grass within reach leaves nothing to catch.
1131. **If pits do spread (1130 b), should a stone or brick hearth stop it?**
      Recommended: yes, a fire on paving or fireclay bricks (`Fires.on_hearth`) never sparks into grass, which also answers the stone ring idea from question 521.
