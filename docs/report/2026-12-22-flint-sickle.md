# Build report: the flint sickle (2026-12-22)

Block chose the flint sickle from the ranking of survival systems still missing against Vintage Story.
Branch `claude/project-thread-af2csy`, draft pull request; as Block decided in questions 2040 to 2042 (sweep, a quarter of the ears lost without a sickle, flakes in a grooved haft with glue required) (`docs/questions/q2040-flint-sickle.md`).

## What was built

- `sickle` item (form `sickle`, new tool action `reap`), named by its flakes' stone ("Flint sickle", "Chert sickle"...): a stick carved into a haft, grooved, the groove filled with pitch or birch tar (not optional), 3 sharp flakes pressed in (recipe `sickle`).
- `Reaping` helper: with the sickle, E on tall grass cuts the stand and one on either side across the way the player faces; E on wild or sown einkorn or barley reaps up to 5 ripe stands of that grain within 1.1 m. One wear a stroke, one message.
- Ripe wild cereal ears shatter by hand or flake: 3 of 4 ears (a quarter lost), wild and sown alike; the sickle keeps all 4. This lowers today's hand yield of grain on purpose (question 2041 (a)).
- Target box lines say what the sickle will do and when ears will shatter; the grass line now also says when a held flake cuts rather than pulls.
- Art: voxel cell model, held and ground look, and icon from `tools/items/sickle_art.py`; preview `previews/sickle/sickle_preview_v1.png` (waiting for Block's OK).
- Field guide page "Reaping with a sickle" (text only; picture asked in question 2046).

## Tests

- New smoke step `smoke_sickle` (`tests/smoke_sickle.gd`): recipe and data, crafting it on a stone, hand shattering, a sweep of 3 grain stands, wear, sown crops with a flake and with the sickle, a sweep of 3 grass stands.
- `smoke_m5_farming` still passes (its harvest check asks for at least 2 ears).
