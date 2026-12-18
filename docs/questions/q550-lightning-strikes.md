# Questions 550 and 551

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by lightning strikes (2026-12-18):

550. **How often lightning strikes:** first draft: at full storm about 3 strikes a game hour come down within 256 m of a player, and each hits the tallest thing more than 4 m up within 20 m of where it lands (`data/climate.json` "storms" "ground": `chance`, `attract_m`).
     In a forest nearly every strike finds a tree, so a long storm lights a few trees (heavy rain soon puts most out).
     Rarer, as Block's first answer said ("a rare strike"), or as is?
     Recommended: keep it until a playtest, and lower `chance` if storms light too many trees.
     **Answered by Block (2026-12-18): strikes should be seen more often, but only occasionally start a fire, about 1 an in-game hour at most.**
     So a storm shows more flashes and bolts than today, and only a share of them set what they hit alight, capped near one fire-starting strike a game hour.
     Built on `claude/project-thread-ogicun`: `chance` 0.0025 (about 7 or 8 strikes a game hour within 256 m at full storm), `fire_share` 0.35 and `fires_per_hour` 1 in `data/climate.json` "storms" "ground" (`Lightning.may_light`), and bolts drawn out to 768 m, wider far off and flickering.
551. **Strikes that find nothing tall:** following Block's rule, a strike with nothing over 4 m within 20 m goes into the ground and does nothing.
     Should one landing in open country set dry tall grass alight where it lands (it does in real grassland in a dry storm)?
     Options: (a) no, only things over 4 m (as now); (b) yes, dry grass where it lands, only when the ground is dry (no rain at that spot).
     Recommended: (a) for now.
     **Answered by Block (2026-12-18): (b), dry grass where it lands catches, only when there is no rain at that spot.**
     These count toward the roughly one fire-starting strike a game hour of question 550.
     Built on `claude/project-thread-ogicun`: a strike can land up to `throw_m` (1.5 km) out from the storm it comes from, so now and then one lands where no rain falls; with nothing tall to hit it lights the tall grass there when no rain is falling, no snow lies and the ground is dry (`Lightning.grass_candidate`, `dry_spot`, `grass_dry_below`).
