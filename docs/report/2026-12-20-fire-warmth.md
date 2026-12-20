# A fire's warmth is stronger (2026-12-20)

Asked for by Block (2026-12-20): "warming buff from fire is too small".
Branch `claude/project-thread-g1jgcg`.

## What the player sees

- Beside a well-burning fire of good wood you now feel up to about 28 degrees of warmth (the HUD's fire badge), up from 14; kindling gives about 14 and embers about 10, fading to nothing at 5 m as before.
- On the first night (air about 1.5 degrees) a fire alone now keeps you warm even when soaked; on a winter night it no longer leaves you shivering beside it in warm clothes.
- You warm back up faster the warmer you feel: beside a good fire about 3 to 4 degrees a game hour, instead of 1.5 whatever the fire.
- The field guide's fire page shows the new number, and says the warmer you feel the faster you warm up.

## How it works

- `data/fire.json` `felt_mult` (2): `Fires.warmth_for` (the player's fire warmth) is `Fires.felt_warmth` of the air warmth `Fires.warmth_at` gives.
  Food spoiling, drying racks, clothes racks and room warmth keep using the air warmth, so they are unchanged.
- `data/survival.json` body `warm_per_c_hour` (0.08) and `warm_max_per_hour` (4): `Survival.step` warms you by `warm_per_hour` plus `warm_per_c_hour` per degree over what you need, up to the cap.
  This applies to every warmth source (a shelter or a warm afternoon too), not only fire.
- Both new keys are checked by `GameData` at startup.
- No save change.

## Tests

- `test_m4_fire`: the player's fire warmth is `felt_mult` times the air warmth, and a fire close by warms a cold body back up faster than air just warm enough, within the cap.

## Open

- Questions 1100 to 1102 (`docs/questions/q1100-fire-warmth.md`).
