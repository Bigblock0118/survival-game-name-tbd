# Predator stock for wolves and bears (2026-12-24)

Block's answer to question 2233 (b), 2026-12-23: wolves and bears get a stock that thins when they are killed.

- `data/animals.json` "stocks" has a new group, predators: wolf and bear, take 0.25 each, recover_days 30, with its own few and scarce remarks.
  Nothing else in `WildStocks` changed: every player's kill, bleed-out, fall, pit or grabbed young that already took from a stock now takes from this one for a wolf or bear.
- What follows: wolves' `max_near` is scaled by the stock where the player stands, so fewer come on a wolf night and packs get smaller, and the spawn roll for a wolf or bear follows the level where it would appear.
- The field guide page "Game and fish stocks" says wolves and bears are counted together and come back slowest.
- No save version change: stocks are saved by group name, and a save without a predators entry reads as full.
- Checks: `tests/smoke_wild_stocks.gd` now checks the shared group, a wolf kill thinning it by its take, a bear reading the same level, fewer wolves allowed near, and no wolves coming on a wolf night where they are hunted out (with full stocks the same night brings two, checked by hand).
- New open questions 3840 to 3842 (one group or two, the numbers, raids by unseen animals).
