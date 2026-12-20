# Exhaustion and the six-hour sleep (2026-12-20)

Asked for by Block (2026-12-20): "Tiredness should be labeled exhaustion, it should also only take 6hrs of sleep to reset."
Branch `claude/project-thread-ud3khr`.

## What changed

- The player sees "exhaustion" wherever tiredness showed: the HUD meter (was "Rest"), its stage messages, the stage names, the field guide page (now "Sleep and exhaustion"), the sleep screen ("h of exhaustion left"), the crosshair on bedding, and the "not exhausted enough to sleep yet" refusal.
- Stage names (`data/survival.json`): Mildly exhausted from 16 h awake, Exhausted from 24 h, Severely exhausted from 36 h (were Tired, Very tired, Exhausted); their effects are unchanged.
- The HUD's Exhaustion bar now fills as exhaustion builds (empty when rested), so the bar matches its name.
- Only labels changed in the data: the `fatigue` key in `data/survival.json` and the vitals key `awake` stay, so saves and co-op are untouched and `SaveSystem.VERSION` stays.

## How recovery changed

- Before: each hour asleep took away 2 hours awake (`recover_per_hour` 2), so a 16-hour day took 8 hours of sleep and a collapse at 48 hours took 24.
- Now (`full_rest_hours` 6, `full_rest_floor_h` 16): when you lie down the game notes how many hours awake you have (vitals `sleep_from`), and each hour asleep takes away a sixth of that, so six hours on the bare ground clear any amount (`Survival.rest_per_hour`).
  The pace is never slower than a 16-hour day's (2.67 hours an hour), so a short sleep from light exhaustion still ends quickly: 10 hours awake are gone in under 4 hours.
- Kyle's better beds still multiply the pace: a full sleep takes 4.8 hours on the reed mat and 4 on the down bedroll.
- Collapsing at 48 hours sets the same pace, so it too clears in six hours.

## Interrupted and partial sleep

- A partial sleep still works: getting up (Z) keeps what was cleared, and three hours asleep clear half of what you lay down with.
- Lying down again sets a new pace from what is left (never slower than a 16-hour day's).
  From light exhaustion that costs nothing extra; from heavy exhaustion a broken sleep takes somewhat longer in all (from 30 hours awake, broken at 3 hours: 15 left, then 5.6 hours more).
- Waking from the cold works as before and clears the pace too.
- Old saves with a player asleep pick the pace up from where they are when loaded.

## Tests

- `tests/smoke_test.gd` (`test_m3_survival`): updated stage names and messages; new checks that 10, 30 and 47 hours awake clear within six hours on the bare ground (30 and 47 take the full six), and that a sleep cut short and picked up again clears the rest.
- Open questions 1170 and 1171 in `docs/questions/q1170-exhaustion-and-sleep.md`.
