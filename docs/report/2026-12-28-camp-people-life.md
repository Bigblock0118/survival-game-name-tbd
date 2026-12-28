# Camp people: small signs of life (pull request 1149)

Asked for by Block, 2026-12-28: settlers only walked, stood or sat, and all of them breathed in lockstep.

- Each person's idle breath starts at its own point, from their entity id.
- Blinks every 3 to 6 s, shut and open over 0.12 s; the eyelids themselves are `PlayerFace.set_blink`, which comes with the painted eyes.
- Heads turn smoothly to a player within 5 m, and else to the fire, a neighbour or straight ahead.
- Camp work by role: a spear or leister carried, a basket carried, a pot stirred, the fire tended, things laid by while sitting.
- A faint disc under their feet on every preset.

View only: no save change and nothing new for co-op to send.
New code is in `scripts/entities/people_life.gd`, its numbers in `data/motions.json` "camp_life", its checks in `tests/smoke_people_life.gd`.
