# Questions 112100 to 112103: wild leek carpets and oxbow reeds

Raised by implementing Block's card answers in questions 3304 (`docs/questions/q3300-wildwood.md`) and 3435 (`docs/questions/q3430-floodplain.md`) in pull request 1121.
These are first-draft tuning numbers for the wild leek (`ramps`) carpets on the wildwood floor and their seasonal die-back.
Oxbow reed and rush placement reuses the existing pond-marsh constants (`WorldGenerator.MARSH_M`, 6 m, 2 m grid, distance fade and patch density).

112100. **How wide should the wildwood's wild leek carpets be?**
        Built: `GenPlacement.WILDWOOD_RAMPS_PATCH_M` is `32.0` m, using the two-octave colony noise with a small ragged edge jitter (`±0.04`).
        **As built until a playtest (Block's rule, 2026-12-24).**

112101. **How much of the wildwood floor should wild leek carpets cover?**
        Built: `GenPlacement.WILDWOOD_RAMPS_COVER` is `0.35` (about a third of the `forest_floor` leaf litter).
        **As built until a playtest (Block's rule, 2026-12-24).**

112102. **How thick should wild leeks stand inside a carpet?**
        Built: `GenPlacement.WILDWOOD_RAMPS_STEP` is `2` m and `GenPlacement.WILDWOOD_RAMPS_FILL` is `0.6`, averaging roughly 13 stands per 16×16 chunk across the wildwood and peaking around 38 in a solid carpet heart (modest per-chunk counts per `.claude/rules/frame-time.md`).
        **As built until a playtest (Block's rule, 2026-12-24).**

112103. **When should wild leek die back for the year?**
        Built: `hidden_months` on `ramps` in `data/plants.json` is `[4, 11]`, so wild stands show in early spring through early summer (months 0–3, matching existing `"flowering": [2, 3]`) and die back from mid summer through late winter. Tended garden crops (`crop: true`) stay visible.
        **As built until a playtest (Block's rule, 2026-12-24).**
