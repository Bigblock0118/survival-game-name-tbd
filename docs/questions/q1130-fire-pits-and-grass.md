# Questions 1130 to 1139

Unanswered questions here are open as issue #1215: answer there.

Raised by Block's asks "Firepits should spread to tall grass" and "We need some more fire spread dangers even if a pit doesn't spread" (2026-12-20).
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
**Answered by Block (2026-12-24): (a), keep Kyle's rule: a fire pit never spreads to tall grass; only a lit torch or lightning starts a grass fire.** Not built, as before. Kyle's decision (question 521) stands. Question 1131 only matters if this changes.

1131. **If pits do spread (1130 b), should a stone or brick hearth stop it?**
      Recommended: yes, a fire on paving or fireclay bricks (`Fires.on_hearth`) never sparks into grass, which also answers the stone ring idea from question 521.
1132. **Wind-blown embers: are the numbers right?**
      Block chose (2026-12-20) to add wind-blown embers as the new fire danger, and only that for now.
      Built as a first draft (`FireEmbers`, `data/fire.json` "spread" "embers"): from a wind of 0.4 of full strength, a burning tree throws up to 6 embers a game hour at full wind (a woodpile 0.6 and a built piece 0.5 of that), each landing 3 to 12 m downwind (times the wind) and catching by the target's catch times the dryness there.
      In a wind of 0.7 a burning tree lights about three spots ahead of it in dry summer grass before it burns out.
      Options: (a) keep these until a playtest (recommended); (b) fewer or shorter throws if windy days burn too much; (c) more, if fires still feel tame.
      **Answered by Block (2026-12-21, on a card): (a), keep these numbers until a playtest.**
1133. **Other fire dangers Block passed on for now (2026-12-20):** offered with the embers and not chosen, kept here so they aren't lost.

**Answered by Block (2026-12-24): leave both out for now (smouldering remains and torches in grass).** Not built; they stay in this note for later.
      (a) Smouldering remains: a burned stump or woodpile keeps glowing for a few game hours, and a dry wind can relight the grass round it until it is doused.
      (b) Torches set in the ground: a lit torch pushed into tall grass, or right under a low thatch roof or against a wall panel, can slowly set it alight.
      Not built; open if anyone wants them later.


**Answered by Block (2026-12-24): (a), yes, a stone or brick hearth stops sparks, if pits ever spread.** Not built. Moot while 1130 stays with Kyle's rule.