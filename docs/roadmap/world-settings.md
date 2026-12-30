# World generation settings (plan)

Part of the plan in `ROADMAP.md`.
Not built, and not yet designed.

- **Asked for by Block (2026-12-30):** world generation settings belong on the roadmap: choices made when a new world is created.
- Which settings there are, their choices and when they are built are not decided.

## What a new world can be given today

The New game page has the world's name, its [season length](first-winter.md), "One life only", cheats and co-op.

## Decisions that already bear on this

- Each new world gets a random seed, with no seed field (Block, 2026-12-19, [question 750](../questions/q750-start-menu.md)).
- Options that change the rules, such as hunger rate and day length: none for now, and a world settings screen once the M6 tuning pass settles the numbers (Block, 2026-12-18, [question 121](../questions/q107-m5-cellars-and-smokehouses.md)).

## Possible settings (proposals, none approved)

- A seed field, blank meaning random (this would change the answer to question 750).
- How hilly the land is, and how much of it is water or forest.
- A colder or warmer start.
- How common flint and ores are.
- How much wildlife there is.

## Before building

- A short spec with a picture of the New game page, approved by Block or Kyle.
- A setting is fixed when the world is made, kept in `world.cfg` and the save, and sent to joined players, as the season length is (`scripts/gameplay/season_length.gd`).
- The usual choices must generate the same world as today (`tests/golden/generation.txt`).
- Settings that shape rivers, coasts or biomes touch Kyle's work, so Kyle is asked too.
