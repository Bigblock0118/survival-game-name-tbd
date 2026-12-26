# Co-op build check covers the per-feature data files (2026-12-24)

Owner: Block, from the project review ("implement what we can now").

- `CoopBuild.data_print_of` hashed only `data/*.json`, so a copy missing a feature's `data/items/NAME.json`, `data/guide/NAME.json` or `data/textures/NAME.json` (the parts `DataParts` merges in) had the same fingerprint as the host and joined with items the host didn't know.
- It now hashes those three folders' `.json` files too, named with their folder, in name order, with carriage returns dropped as before. A missing folder is fine.
- With no part files yet on main the fingerprint doesn't change.
- Other folders under `data/` and non-json files still don't count.
- Smoke: `smoke_coop_invite` adds a check that adding or editing a part file in each of the three folders changes the fingerprint, and that CRLF, other folders and non-json files don't.
- No save version change, no protocol change (the fingerprint is compared as before).
