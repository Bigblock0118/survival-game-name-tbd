# Tech tree page fit and crafting tile names (2026-12-26)

Two of the five failures from build 15's picture tour on Kyle's card (RX 5600 XT, Direct3D 12), carried from Kyle's draft pull request 941 when Kyle handed it to Block's side.

- **Tech tree page blank when the guide opens straight onto it.** `GuidePanel.fit_screen()` read the guide's minimum size before the tech tree's heading had a width, so it asked for one word a line and sized the guide about 2,800 px tall; the tree was drawn off screen. `_refit_next_frame()` fits it again a frame later, from `open_on` and when the page column widens for the tree. A headless run of the main scene at 1600 x 900 gave 2,808 px before and 765 px after.
- **Crafting goal tile names cut off mid-word** ("Stone sickle (three flakes glued in a"). `CraftPicker.tile_name()` measures the name with the label's font; past three lines it leaves off the note in brackets, and the whole name goes in the tile's tooltip. The label also ends in "…" as a last resort.

The far sea sheet and gale white caps from the same tour stay on 941 for a look on a graphics card, and the waterfall seam is a separate follow-up.

Tests: two new checks in `tests/smoke_craft_goals.gd`; `smoke_craft_goals` and `smoke_tech_tree` pass. No save version change.
