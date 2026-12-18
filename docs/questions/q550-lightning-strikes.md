# Questions 550 and 551

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by lightning strikes (2026-12-18):

550. **How often lightning strikes:** first draft: at full storm about 3 strikes a game hour come down within 256 m of a player, and each hits the tallest thing more than 4 m up within 20 m of where it lands (`data/climate.json` "storms" "ground": `chance`, `attract_m`).
     In a forest nearly every strike finds a tree, so a long storm lights a few trees (heavy rain soon puts most out).
     Rarer, as Block's first answer said ("a rare strike"), or as is?
     Recommended: keep it until a playtest, and lower `chance` if storms light too many trees.
     **Answered by Block (2026-12-18): strikes should be seen more often, but only occasionally start a fire, about 1 an in-game hour at most.**
     So a storm shows more flashes and bolts than today, and only a share of them set what they hit alight, capped near one fire-starting strike a game hour.
     Not built yet (needs code: a seen-strike rate apart from the fire-starting one in `data/climate.json` "storms").
551. **Strikes that find nothing tall:** following Block's rule, a strike with nothing over 4 m within 20 m goes into the ground and does nothing.
     Should one landing in open country set dry tall grass alight where it lands (it does in real grassland in a dry storm)?
     Options: (a) no, only things over 4 m (as now); (b) yes, dry grass where it lands, only when the ground is dry (no rain at that spot).
     Recommended: (a) for now.
     **Answered by Block (2026-12-18): (b), dry grass where it lands catches, only when there is no rain at that spot.**
     These count toward the roughly one fire-starting strike a game hour of question 550.
     Not built yet (needs code).
