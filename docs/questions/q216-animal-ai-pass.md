# Questions 216 to 220, 430 and 431

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the animal AI pass (M4.1):

216. **A sneak key for stalking:** answered by Block (2026-12-18): **a sneak key, with the crouch on the co-op body:** held, it walks at about a third of the speed with the eye lower, and animals count it as nearly still.
     First draft built on `claude/project-thread-d12qny` (Ctrl).
217. **Scent on the wind:** answered by Block (2026-12-18): **no:** prey notice a player by sight and motion only, not by scent on the wind.
218. **Wolf pack size:** answered by Block (2026-12-18): **single wolves first:** lone wolves for the first few nights, packs of 2 to 3 later.
     First draft built on `claude/project-thread-d12qny` (packs from the fifth night).
219. **The blood trail's look:** answered by Block (2026-12-18): **a blood decal texture,** shown to Block as a preview first.
     Built on `claude/project-thread-d12qny`; the preview waits on Block's OK.
220. **The rest of the animal AI pass:** answered by Block (2026-12-18): **all three together in one pass:** D (wolves and foxes hunting hares and deer, kills to scavenge), F (raiders walking to placed storage, animals walking into traps) and G (bedding down in cover, flushing when you come close).
     First draft built on `claude/project-thread-d12qny`.
430. **Predators and the player's kills (raised by the animal AI pass):** wolves and foxes now hunt and feed on their own kills, but don't come for carcasses, butchery waste or meat a player leaves lying.
     Options: (a) leave it; (b) foxes and wolves nearby walk to an unattended carcass or meat on the ground and eat some, like raiders; (c) (b), and a carcass left near camp draws wolves on the nights after.
     Recommended: (b).
     **Answered by Block (2026-12-18): (b).** Built (first draft): with no prey about, a fox or wolf in its hours may walk to a carcass, or raw, cooked, dried or smoked meat or fish, fat, marrow or brains lying on the ground within 30 m that no player is within 12 m of and no burning fire within 8 m or dog guards, eat a quarter of a carcass or a portion or two of the food, and feed there a while (`Predators` state `scavenge`, numbers in `data/animals.json` "scavenge"); the carcass then reads "picked at by a fox".
431. **Walk-in numbers:** a live animal near a set trap walks into it at 0.5x the trap's hourly chance each time it picks where to go (several times a minute), and a fox near food left out heads for it at 0.05 each pick, on top of the hourly rolls.
     Should walk-ins replace the hourly rolls while a player is close enough to see the animals (so a trap isn't checked twice), or stay on top of them?
     Recommended: stay on top for now, and tune after a playtest.
     **Answered by Block (2026-12-18): keep the hourly rolls as built (walk-ins on top) and tune after a playtest.**
