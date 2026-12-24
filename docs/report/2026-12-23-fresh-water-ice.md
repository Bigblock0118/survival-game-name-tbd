# Fresh water freezes mostly in winter (2026-12-23)

Asked for by Kyle: "the normal water is freezing way to easy", "we need to make it freeze over mostly in the winter".
He found ponds iced over on a new world's first day at 5 degrees with green grass round them.

## What was wrong

The ice was real, not drawn wrongly.
A world works out snow and ice from the midsummer before day 1, so a new world starts with what that winter left.
The first draft (Block, question 200) thawed ice at 0.04 cm a degree-hour, about 5 cm on a mild day, and the map's latitude changes by a degree every 200 m.
Over 120 seeds, about 1 in 5 mild spots from about 1 km north of the start still had ice on day 1, up to 15 cm.
After a thaw the water sat at 0 degrees, so one frosty night froze it again, and a lake froze at the same time as a puddle.

## What changed

- Ice starts only after a cold spell: the air's mean over about two days below -1 degrees (`freeze_spell_h`, `freeze_spell_c`).
- The spring sun melts it (`sun_melt_cm_per_h`, by the day's light and the season's sun height), rain on it too, and it thaws faster a degree (0.04 to 0.08 cm).
- Deep water (a lake's middle, from 5 m) stays warm longer (`deep_cool_per_h`) and freezes about a week after shallow water (to 2 m); the ice between is blended by depth, in the game (`Ice.still_cm`, `Ice.depth_at`) and in the water shader (`deep_ice_cm`), so a lake's edges ice first.
- Tab's Surroundings says whether the lakes are frozen over or still open.

On three seeds, walkable ice: none at the start latitude (thin ice on a few winter nights), a few days 400 m north, 13 to 19 days 800 m north, all in winter; 1.5 km north from late autumn to the first days of spring; 3 km north about seven weeks.
The first draft gave 0 to 3, 7 to 15, 18 to 25 and 38 to 44 days at the same places, running into mid spring.

Nothing saved changes (the ice comes from the clock and the seed), so there is no save version change.
New smoke checks in `tests/smoke_winter.gd`: a cold spell, not one night; the sun melts faster; ponds before lakes; ice by depth; open ponds on a new world's first two days; no ice by mid spring 1.5 km north.
Block's view: question 3150.
