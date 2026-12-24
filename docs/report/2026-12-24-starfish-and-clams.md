# Starfish, clams and shells on the beach (2026-12-24)

Asked for by Kyle: "we need to add star fish ad clams", and "also shells around maybe one can be made into a knife for carving".
Kyle chose starfish, cockles and razor clams, and OK'd the model pictures before the build.

## What was built

- Cockle beds and razor clam beds on the sand a low tide bares (`sea_flats`), starfish at the sea's edge, and empty shells on the dry sand along the tide line (`sea_beach`).
- Cockles picked by hand; razor clams dug with a digging stick (E says to dig them); both raw shellfish that roast or boil.
- Starfish: not food, a fertiliser and compost.
- Cockle shell: scrapes, peels bark, scoops ash. Razor shell: a small carving knife (form `flake`, carves at 0.6 of a stone flake's speed, half its durability). Both crush into shell grit.
- Voxel models, far sprites and icons from `tools/items/shellfish_art.py`; field guide lines on the Sea life page and item notes.
- `SaveSystem.VERSION` 75: four more generated shore species shift generated entity ids along the coast.

## Tests

- `tests/smoke_sea_life.gd`: every new shore patch grows on its own ground in the test coast; picking, the dig refusal, digging tools, the razor shell carving, the cockle shell not carving, starfish as fertiliser, shells to grit.

## Open

- Questions 3840 to 3842 (`docs/questions/q3840-shellfish.md`) and 3043.
