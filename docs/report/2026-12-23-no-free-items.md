# No free items (2026-12-23)

Kyle: "some items duplicate when you break them like the building ones", then "add the test and a few others, we don't want people breaking the game for loot".

- **The building pieces:** already fixed on main by pull request 475 (Block's co-op playtest, 2026-12-22): a piece placed from a stack kept the whole stack's count. Kyle's playtest copy before 2026-12-23 was older than that fix.
- **New smoke step `smoke_no_free_items`** (`tests/smoke_no_free_items.gd`, about 24 s): counts every item held and lying near by before and after, and fails on any item that grew.
  - Every placeable item (236 kinds) set down on flat ground from a stack of three and taken back three times: by a swing, hold E, E and picking up what was left.
  - A beam run between two piers taken down three times, then let fall three times by pulling a pier.
  - A rafter covered in thatch, bark shingles and sod, taken off piece by piece, then brought down whole with its coverings on.
  - A stone axe head with a haft put in, taken apart three times.
  - A kiln of fireclay bricks built and taken down three times.
  - Dropping one, some, a stack and all carried, then picking them up one at a time and as a pile.
  - Moving, splitting, merging and shift-clicking stacks.
- **Found and fixed:** wood scraps laid as a fire's tinder came back as a tinder bundle when taken back with E (one scrap made one bundle). The fire now keeps the tinder's item (`e["tinder"]["item"]`, `Fires.tinder_item`); tinder laid in an older save still comes back as a bundle. Without the fix the sweep fails on `wood_scraps: tinder_bundle +3`.
- Not covered yet: rope ladders and bridges (their own steps already check the give-back), hoists, weirs, mills and machines, storage with things inside.
- No save format change.
