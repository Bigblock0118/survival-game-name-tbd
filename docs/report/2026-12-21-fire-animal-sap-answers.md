# Fire reach, kept animals, ground food raids and sap bores (2026-12-21)

Asked for by Block (2026-12-21), answering questions 1102, 1010, 971 and 1030 on decision cards.
Branch `claude/project-thread-3k891c`.

## What the player sees

- A fire's warmth is full within 2 m and fades to nothing at 6 m (was 1.5 m and 5 m).
  The field guide's fire page reads the new numbers from the data.
- A blow beside a penned goat, a dog or other kept animal no longer hits it by a near miss: only the look line on the animal does.
  Wild animals keep the small aim slack.
- Food left lying on the ground is the first thing raiders take.
  A fox or wolf walking in heads for it before any store, and a raid that would have hit a store takes unguarded food lying within 12 m of it instead.
  A player close by, a dog or a burning fire guard it as they guard a store.
  The field guide's raiders page says so.
- A sap spout and the healed tap scars sit on the birch trunk as drawn, instead of floating or sinking at the tree's nominal radius.

## How it works

- `data/fire.json`: `full_radius_m` 2, `radius_m` 6 (still within `EntityManager.BUCKET`).
- `Thrust.find` grows a kept animal's box by 0 instead of `thrust_aim_m`.
- `Raiders.step_ground` (from `Gathering.cure_entity`), `ground_food_near`, `take_ground`, and `WalkIns` kind `raid_ground`; numbers `ground_mult` and `ground_first_m` in `data/animals.json` "raiders".
  Rolls are seeded by the item's id and the hour and keep no state on the item.
- `TreeBark` (new, `scripts/entities/`): measures the pack birch's trunk band by band, applies the tree's girth step, lean and turn, and gives `bore_pos`; `SapViews` uses it.
  `EntityViews` takes the tree's transform and pack test from it.

## How it was tested

- New steps `smoke_ground_raids` and `smoke_tap_bark`; new checks in `smoke_strikes` and the fire warmth step.
- The bore sits within 2.2 cm of the drawn bark in the test (it was 5.9 cm off at the tree's radius).

## Left

- Thrown and shot missiles still use their own aim slack for every animal (not part of question 1010).
- No screenshot was taken of the sap bore; it is checked against the drawn mesh.
