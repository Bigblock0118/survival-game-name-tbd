# Standing in a fire burns you (2026-12-20)

Asked for by Kyle (2026-12-20): "make the fire burn you if you stand in it".
Branch `claude/project-thread-tq64xl`.

## What the player sees

- Standing in a lit campfire costs health fast, and the first moment you burn you are told "You're standing in the fire: it burns you. Get out of it!".
- A fire on fuel kills you in about 10 game minutes (20 real seconds); kindling, embers and tinder burn you less; green wood burns cooler.
- Burning grass and burning trees burn you too, now faster than before (they cost 90 health a game hour, now about 300 for grass and 600 for a tree).
- You don't heal while you burn; a sleeper wakes; dying this way says "You died of burns".
- A laid fire that isn't lit, a dead fire pit, standing beside a fire and stepping over one don't burn.
- The field guide's fire page says so.

## How it works

- `FireBurns` (new helper), stepped from `Fires.step_all` each game minute; numbers in `data/fire.json` "burns", validated by `GameData`.
- It replaces `FireSpread.hurt_players` (which now forwards to it) and the old `spread.hurt_per_hour`; it runs whether fire spread is on or off, and never while survival is frozen.
- It leaves a mark on the vitals that `Survival.step` reads to skip healing and to name the death "burns".
- No save change: the mark is cleared each minute.

## How it was tested

- New smoke step `smoke_fire_burns` (`tests/smoke_fire_burns.gd`): a fire on fuel burns, embers less, a laid or dead fire, standing beside and stepping over don't, a minute costs health and warns, no healing, staying in kills as "burns" after 5 to 20 game minutes, burning grass burns less than a campfire.
- `smoke_fire_spread` still passes (its standing-in-grass-fire check now goes through `FireBurns`).
- Full smoke suite run locally.

## Left open

- Questions 1050 to 1052: the numbers, whether clothes or wetness change it, and lasting burn wounds.
