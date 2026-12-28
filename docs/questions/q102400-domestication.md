# Questions 102400 to 102409: grain domestication

Raised by building Block's answer to question 2215 (a) (`docs/questions/q2210-vintage-story-ideas.md`, pull request 1024).
Numbers are recorded as built until a playtest (Block's rule, 2026-12-24).
Non-number design choices stay open until Block or Kyle answers them.
See "Open questions" in `ROADMAP.md` for the rules.

102400. **Domestication tuning numbers.** As built until a playtest (Block's rule, 2026-12-24) in `data/soil.json` (`farming.domestication`), `data/plants.json`, and `data/trade.json`:
        - `good_fit`: `0.75` (minimum plot `mean_fit` at harvest for saved seed to advance one step).
        - `threshold`: `5` (good generations needed before wild einkorn crosses into `emmer` and wild barley crosses into `barley`).
        - `yield_bonus`: `0.35` (maximum extra harvest multiplier earned linearly as `line` climbs from `0` to `threshold`).
        - Domestic crop yield: `6` ears per ripe plot for both `emmer` and `barley` (wild einkorn and barley give `4`).
        - Trade worth: `0.5` hours for `emmer_grain` and `domestic_barley_grain` (wild grains are `0.4`).
102401. **What should happen to a saved seed line harvested from a poorly grown plot?**
        As built, a plot below `good_fit` leaves the line unchanged (does not advance and does not slip back).
        Options:
        (a) Keep the line steady (recommended: matches "seed kept from the best-grown plots rises", avoids punishing one dry season).
        (b) Step the line back by 1 on a poor harvest.
        **Answered by Block (2026-12-28, on a card): (a), keep the line steady (as built).**
102402. **What should happen when a player sows mixed seed lines into one plot?**
        As built, `Farming.sow` takes from the held slot first and averages any mixed lines, flooring down (`floori`).
        Options:
        (a) Take from the held slot first and floor the average if mixed (recommended: simple, never lets wild grain skip generations).
        (b) Always use the lowest line among the seeds sown.
        **Answered by Block (2026-12-28, on a card): (a), take from the held slot first and floor the average if mixed (as built).**
