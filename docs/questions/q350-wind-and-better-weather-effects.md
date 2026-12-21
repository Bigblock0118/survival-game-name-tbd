# Questions 350 to 354

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by wind and better weather effects (`claude/project-thread-obp08i`, 2026-12-18):

350. **Windmills:** answered by Block (2026-12-18): **(a), a post mill grinding grain in the bronze age,** with farming's flour, sharing machine parts with world generation's waterwheels.
     The power hook (`Wind.sail_power_w`) is built; the mill is not.
     Block moved the post mill and the waterwheel mill to the copper age on 2026-12-21 (question 1470).
351. **Lightning strikes:** answered by Block (2026-12-18): **a rare strike on a tall tree within 250 m leaves a burning snag** (fire from the sky); lightning never hits players.
     Widened by Block the same day: **lightning hits any block or object more than 4 m above the ground, and sets it alight if it is flammable.** First draft built on `claude/project-thread-7zfaf7` (see "Lightning strikes and fires" under seasons and weather).
352. **Wind and spreading fire:** answered by Block (2026-12-18): **yes, build it soon:** fires can spread downwind to dry grass, woodpiles and thatch in any dry weather, in the next pass.
     Answered by Kyle (2026-12-18): **build fire spread now, to everything flammable including standing trees; only flammable things burn.** It runs further and faster downwind and in any season, scaled by the season's dryness (built: see "Fire spread" under M4).
353. **Wind numbers:** first-draft numbers in `data/climate.json` "wind": 17 m/s at the strongest (a gale), a thrown spear in a 10 m/s cross wind drifts about 3 degrees and an arrow 1.5, fires burn up to 1.5x faster, drying up to 1.6x, walking into a gale up to 25% slower.
     Right?
     Answered by Block (2026-12-18): **keep them** until a playtest says otherwise.
354. **Local wind:** answered by Block (2026-12-18): **yes, built together with local weather (question 203):** hills, valleys and woods shelter or funnel the wind (calmer in a hollow or wood, stronger on a ridge).
     **Built (first draft, branch `claude/project-thread-u1gq4v`):** see "Local wind" under seasons and weather.
