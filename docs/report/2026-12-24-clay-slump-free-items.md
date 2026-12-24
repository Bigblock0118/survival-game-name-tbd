# Unfired clay no longer slumps into free clay (2026-12-24)

Grok's review of pull request 677 found that one lump of clay rolled three clay cores, and each core slumped back into a whole lump of clay in rain or water.
The same held for spindle whorls (four from one lump), loom weights (two) and wet mud bricks (two).

- Fixed: `Pottery.slump_share` shares the clay a recipe took among the pieces it makes, and slumping rounds the sum down, on the ground and when carried into water (`docs/design/pottery.md`).
- Pieces made by step recipes (moulds, clay cores, mud bricks, fireclay linings, shafts, tuyeres and bricks) now slump back into their recipe's input, so fireclay pieces give back fireclay instead of plain clay.
- Test: a new round in `tests/smoke_no_free_items.gd` slumps a whole batch of every unfired clay item one at a time, as one stack and carried, and checks none gives back more than its recipe took.
  On main before the fix it fails for the four items above.
- No save version change.
