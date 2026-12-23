# Approved mushroom artwork
Block reviewed and approved the voxel geometry on 2026-12-23.
The 16 world fruiting models, 16 distant sprites, and their sprite frame sizes are integrated using their existing IDs. No gameplay, definitions or save versions change.
The 16 raw/cooked picked-item box models and matching 16 inventory icons are provided separately in `approved-assets/` as a scoped art handoff. The current runtime picked models and icons remain unchanged.
**Claude integration:** merge only the sixteen entries in `approved-assets/mushroom_voxel_items.json` into the existing supplemental box-model overlay `assets/models/voxel_items_more.json` (or a dedicated approved registry); copy the matching `approved-assets/items/*.png` to `assets/textures/items/`. Do not overwrite unrelated registry data. The renderer loads the supplemental box models over the original shared registry. No mechanics change.
Picked models retain exactly the approved occupied cells and use at most 32 RGB shades, below Godot's 256 surfaces-per-mesh limit. Icons were re-rendered from the same consolidated palette.
Standalone art generators are supplied as reproducible source, not runtime GDScript; set GAME_REPO to the checkout when generating.
Previews are offline renders of the supplied geometry; not Godot playtest screenshots.
World cells increase from 13,462 to 35,495 (2.64x), so check real GPU performance and visibility before merging.
The first targeted smoke run caught the 256-surface limit (169 passed, 480 failed); the palette-corrected locally integrated set then passed all targeted checks (169 passed, 0 failed). The separately scoped handoff contains those corrected assets. Full CI and visual tests remain required.
