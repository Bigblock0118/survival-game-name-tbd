# Stump coppice shoots (2026-12-23)

Built Block's answer to question 3532: after a few game seasons a felled tree's stump sends up shoots that can be cut again, as coppice.
Pull request 647 (branch `claude/project-thread-x2ces8`).

- A felled oak, birch, elm or yew stump sends up a ring of shoots on its cut top two seasons (56 game days) after felling (`StumpShoots`, `data/plants.json` "stump_shoots").
- The shoots are a plant stand like a hazel thicket: sprouts, young, mature and a winter stage, cut with an axe or a sharp flake into 2 poles and 3 green sticks of the tree's wood, growing back in about a season.
- Pine and spruce stumps never sprout, and neither does a stump a fire left.
- It runs from the curing pass that already visits the stumps near a player, so far stumps cost nothing until a player comes near.
- New art: voxel models for the four shoot species in every stage, two looks each (`tools/plants/stump_shoots_models.py`), and their far sprites; preview in the project files at `previews/stump-shoots/stump_shoots_v1.png`.
- The field guide's felling page and the pole's item text say how it works.
- Checks: `tests/smoke_stump_shoots.gd` (step `smoke_stump_shoots`).
- Open questions 3590 to 3593 (which trees sprout, alder included, how long, what the cut gives, burned stumps); the build follows the suggestions until Block or Kyle answer.
- No save version bump: the generator skips the new species before counting salts, and old saves' stumps start their wait when first seen.
