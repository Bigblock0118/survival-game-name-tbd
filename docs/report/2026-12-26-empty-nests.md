# Empty nests after taking the eggs (2026-12-26)

- Kyle took the eggs out of a nest and the nest still showed them: duck, goose and grouse nests had one look only.
- They now have an `empty` stage, drawn with the empty nests of Codex's approved art (pull request 680; two models per nest, with far sprites baked from them), until the birds lay again.
- When the pack is too full for all the eggs, the nest keeps showing eggs (`left_stage` in `data/plants.json`).
- No change to what the nests give or how long they take, and no save change; nests already emptied in a saved world show empty at once.
- New checks in the smoke step `smoke_nest_art`.
