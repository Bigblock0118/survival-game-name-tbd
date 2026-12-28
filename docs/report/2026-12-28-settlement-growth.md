# Settlement growth, shrinking and abandonment

- Task: T-0209 (Block's answer to question 2269 (a), `docs/questions/q2260-settlements-and-trade.md`)
- Pull request: 1026

## What changed

- Added `SettlementGrowth` (`scripts/gameplay/settlement_growth.gd`) and `growth` settings in `data/trade.json`, validated in `Settlements.validate`.
- Event-driven between visits (nothing ticks for distant camps): `Settlements.trade` logs food/fuel worth into `supplied_h`, and `Settlements.catch_up` evaluates winter turns (`sn % 4 == 0`) for growth (adding people, specialist roles `potter`/`weaver`/`smith` with `specialist_goods`, and queued extra lean-tos) or hardship (removing non-elder people, abandoning camp below `min_people` or past `abandon_winters`).
- `SettlementGrowth.apply_camp_changes` (host only, on approach) stamps extra lean-tos using existing camp lean-to pieces (zero new art), decays an abandoned camp's roofs/walls/beds leaving cold ashes and bare posts, or restores the camp and relights the fire when a new band resettles it. `BandSmoke` suppresses smoke for abandoned camps and resumes it once resettled.
- Per Block's answer to question 102602 (b), abandoned camps count `empty_winters` across winter turns; once `resettle_winters` pass with no player structures, lit fires, paint, storage or tilled ground within `resettle_clear_m`, a fresh small band (`resettle_people`, fresh `band_gen` and name, cleared goodwill/met/brought/raids) moves in.
- `SettlementGrowth.mark_raided(a, sid, severity)` provides the host-only raids hook (halves stores, removes people, abandons below `min_people`) without building raids.
- Added guide page `data/guide/settlement_growth.json` (in `data/guide_layout.json`) and `tests/smoke_settlement_growth.gd`.

## Save version

No save version bump is needed: every new band record field is optional with a default, and world generation hashes in `tests/golden/generation.txt` are unchanged at save version `105`.
