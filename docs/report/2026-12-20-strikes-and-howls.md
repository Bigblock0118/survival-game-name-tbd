# Strikes along the look line, sprint thrusts and rarer far-off howls (2026-12-20)

Block's 2026-12-20 answers to questions 911, 912 and 794, on branch `claude/project-thread-34lrra`.

## What the player sees

- Every strike now goes where you look, like the spear thrust (question 912): a club, throwing stick, anything else held, or bare hands, catches an animal that a blow passes within 0.3 m of, and a left click at nothing swings at the air (the tool's own swing, and a whiff) instead of doing nothing.
- A club still reaches the usual 3.5 m; spears still reach further.
- A spear, leister or harpoon thrust made at a sprint hits 1.3 times as hard, and you need 1.6 times as long to recover before the next blow of any kind (question 911).
- Far-off wolf howls on a wolf night come less often (0.25 a minute, was 0.4) and only in the first 3 hours of the night, from 21:00 to midnight (question 794).
- The field guide's Hunting page and the F1 help say so.

## How it works

- `Thrust.thrust` (still `request_thrust`, so co-op forwarding is unchanged) now takes any held tool or bare hands (`Thrust.can_strike_line`); a non-thrusting tool answers with action `blow` at its usual reach (`Thrust.reach_m` falls back to `ToolDefs.REACH`).
- `Player._wants_line_strike` (was `_wants_thrust`) sends it when left click is at the air, or an animal within the slack is nearer than what the crosshair is on; with the crosshair on the animal itself a club still strikes through `request_swing`.
- A sprint thrust is judged on the host from `AnimalSenses.speed_of` (the smoothed ground speed it already tracks for stalking) against `hunting.sprint_thrust.min_mps` (5.2 m/s); `Hunting.land_strike` takes a damage `mult`, and the longer recovery moves the player's `last_swing` on, so `_rate_ok` holds the next swing.
  The result carries `sprint` and `recover_s` for the player's cooldown.
- `AnimalSounds.far_howl` takes the hours since the night began and plays nothing past `far_howl.first_hours` (3) in `data/sound.json`.
- No save change.

## Tests

- New `tests/smoke_strikes.gd` (step `smoke_strikes`): club, throwing stick and bare-hand blows along the line, the slack, air swings, a club's reach, standing vs sprinting damage and recovery, and far-off howls early and late in a wolf night through the node.
- `tests/smoke_spear_thrust.gd`: the club check now expects a `blow` along the line, not a refusal (changed on purpose, question 912).

## Left open

- Questions 1010 to 1012: whether the slack spares kept animals, the sprint thrust's numbers, and how rare the howls are.
