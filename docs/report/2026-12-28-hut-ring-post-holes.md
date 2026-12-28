# Hut ring post holes (question 95701 (b))

Branch `claude/project-thread-j7wxtg`, thread "Add Stone Age ruins to find" (Owner: Block).

## What changed

- Block answered question 95701 on a card (2026-12-28): (b), add post holes inside the wall.
- A hut ring now has a ring of 8 post holes 1.8 m from the hearth, inside the dry stone footing (`posts`, `post_m` in `data/discovery.json` "ruins" "hut_ring").
- Each hole is half a block deep: a whole ground block drops to its half, and a half block goes while the block under it drops to its half (`Ruins._hollow`, a "hollow" entry in the site's blocks, laid as generator output by `Ruins.stamp`).
- The hut ring's found text and its field guide paragraph mention the post holes.
- Questions 95702 and 95703 were answered as built: (a) and (a).

## Save version

Raised to main's next number: hut rings beyond the first map now generate differently.
The generation fingerprint covers only the first 1024 m, which has no ruins, so only its version line changes.

## Tested

- `smoke_ruins` checks that a hut ring's post holes lie inside the wall and that each is a half-block hollow in the ground.
