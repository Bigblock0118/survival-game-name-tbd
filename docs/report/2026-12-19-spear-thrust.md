# Spear thrust (2026-12-19)

Asked for by Block (2026-12-19): "Spears need a melee attack".
Branch `claude/project-thread-f5jpv0`.

## What was wrong

- Spears already had a left-click strike, the same as a club's: it worked only with the crosshair exactly on an animal within the 3.5 m reach.
- A left click with nothing in reach did nothing at all (no motion, no sound), so jabbing at a moving hare looked like the spear had no attack.

## What the player sees

- Left click with a wooden or stone-tipped spear, a leister or a harpoon jabs straight where they look (the stab motion), out to about a metre past a club's reach.
- A jab that passes just beside a moving animal still catches it; a wide miss whiffs and takes the swing's time.
- Rock and ground stop it; grass and water don't, so a fish below the surface can be speared.
- With a spear held, the crosshair box on an animal says "LMB Thrust the wooden spear"; the controls page and the field guide's Hunting page describe the thrust.
- At a block or another thing in reach, left click with a spear does what it did before.

## How it works

- `Thrust` (new helper): `can_thrust` (the tool's `strike` has `reach_m`), `find` (nearest animal on the line, box grown by `hunting.thrust_aim_m`, stopped by solid voxels, animals from `EntityManager.near`), `thrust` (rate, both hands, then `Hunting.land_strike`, split out of `Hunting.strike`).
- `GameAuthority.request_thrust(pid, dir)`; forwarded for co-op clients and shown to other players.
- `Player._wants_thrust` and `_thrust`; `Feedback.effects` plays a thud on a hit and a whiff on a miss.
- Data: `reach_m` on the strikes of `wooden_spear`, `stone_tipped_spear`, `leister`, `harpoon` and the `spear` form; `thrust_aim_m` in `data/animals.json` "hunting"; `motions.json` by_action `thrust` → `stab`.

## Tests

- New step `smoke_spear_thrust` (`tests/smoke_spear_thrust.gd`): which tools thrust, a hit on a deer past 3.5 m, the swing rate, a near miss that lands, a wide miss, rock in the way, out of reach, the off-hand rule, a club refused, the motion and co-op wiring.

## Left open

- Questions 910 to 912: the reach and aim numbers, a running thrust, and whether clubs should get the same swing at the air.
- No field guide picture: the thrust is told in one paragraph.
