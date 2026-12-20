# Wind-blown embers (2026-12-20)

Asked for by Block (2026-12-20): "Firepits should spread to tall grass", then "We need some more fire spread dangers even if a pit doesn't spread".
Branch `claude/project-thread-ad2zuu`.

## What was decided

- Fire pits: Kyle's recorded answer to question 521 is that a pit never spreads. Block chose to keep pits safe for now; both views are recorded as question 1130 (nothing built for it).
- New danger: Block chose wind-blown embers only (question 1132). Smouldering remains and torches in the ground were offered and not chosen (question 1133).

## What the player sees

- On a windy day a burning tree, woodpile or building throws embers downwind, 3 to 12 m out, so a fire can jump a path or a cleared gap and start again ahead of itself.
- When an ember sets something alight, players within 40 m are told (at most once every 10 game minutes).
- Grass fires and campfires never throw embers; calm air, rain and wet ground stop them.
- The field guide's "Fire spreading" page says so.

## How it works

- `FireEmbers` (new helper), rolled from `FireSpread._spread_from` in the same seeded spread job after a fire's own spread rolls, so a job split over frames gives the same result.
- Numbers in `data/fire.json` "spread" "embers", validated by `GameData`.
- No save change.

## How it was tested

- New smoke step `smoke_fire_embers` (`tests/smoke_fire_embers.gd`): only a strong wind throws embers, they land downwind within the set distances, an ember lights a wattle panel 5 m downwind and counts as burning, a light wind, wet ground, a grass fire and a campfire throw or light nothing.
- `smoke_fire_spread` still passes.

## Left open

- Questions 1130 (pits and grass, needs Block and Kyle), 1132 (ember numbers), 1133 (dangers not chosen).
