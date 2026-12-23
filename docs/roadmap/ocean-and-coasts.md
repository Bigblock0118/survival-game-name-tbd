# The ocean and coasts: rivers that lead to the sea (asked for by Kyle, 2026-12-23)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Kyle asked (2026-12-23): "can we work on a big project to make the lakes lead to the ocean", then "rivers lead to the ocean I mean".
This is a proposal: nothing is built, and question 2451 in `docs/questions/q2450-ocean-and-coasts.md` is open.
Agent: Claude Code, branch `claude/project-thread-ntstqf`.

## Where the game stands (main, 2026-12-23)

- There is no ocean, sea or coast in the generator, the data or the plan.
- Past the first 1024 m the land is drainage basins 2 km across, each with a lake that its rivers and streams run into (`Basins`, `docs/design/world.md`).
- A lake spills into a lower side neighbour through an outflow river, and each chain of lakes ends in a closed lake at level 16 (`Basins.SINK_LEVEL`); about a third of lakes are closed (decided by Block, question 640).
- The start basin's lake neither spills nor receives (decided by Block, question 642).
- The map opens about 8 km on every side of the start and then stops (`WorldGenerator.SPAN_REGIONS`).

## What Kyle asked for

- **Rivers lead to the ocean (asked for by Kyle, 2026-12-23):** following a river downstream should end at the sea, so the water system joins up.
- **Most lakes drain, a few stay closed (Kyle's view, 2026-12-23: "most drain"):** most chains of lakes run on to the sea, and a few lakes far inland stay closed.
  This changes Block's answer to question 640 (keep closed lakes, about a third of them), so it is open question 2451 with both views until Block agrees; until then the recorded decision stands.

- **Where the sea lies (decided by Kyle, 2026-12-23, question 2450):** seas and bays placed by the seed, so each world has its own coastline.
- **The sea's first stage (decided by Kyle, 2026-12-23, question 2452):** a coast with beaches, river mouths that widen into the sea, and salt water that can't be drunk and boils down to salt.
  Sea fish, tides and boats come as later stages.

## Proposed stages (the order is a suggestion; the first stage's content is Kyle's answer to question 2452)

1. **A sea and a coast.** Sea level below the lowest lake, a shore with beaches, placed by the seed (question 2450).
2. **River mouths.** The chains of lakes that reach the coast run on into the sea through a widening river mouth; basins near the coast drain to it.
3. **More lakes drain (needs question 2451).** The drainage potential falls toward the coast, so most chains end in the sea.
4. **Salt water.** Sea water can't be drunk and boils down to salt in clay pots as brine does (`docs/design/salt.md`).
5. **Later:** sea fish and shore food, tides, waves, boats.

## What it costs

- Generation changes, so `SaveSystem.VERSION` goes up and worlds made before it are refused; `tests/golden/generation.txt` is written again.
- Maps, the water shader, swimming, currents, ambience and the field guide each need a look for the sea.
- The sea is a large flat area of water: its meshing and the walk test on Low need measuring before it merges.

## Status

- Proposal only, on branch `claude/project-thread-ntstqf`; next step: stage 1 (the sea and coast, placed by the seed) on this branch; Block's view on question 2451 is needed before stage 3.
