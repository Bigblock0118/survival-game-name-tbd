# Harpoon on a line (2026-12-24)

Asked for by Kyle: "a bone harpoon on a line for seals and big fish".
Branch `claude/project-thread-h4c5jz` (pull request 788); design in `docs/design/harpoon-lines.md`, questions 4850 to 4854.

- New tool `harpoon_line` (pole, barbed point, 2 cordage, rope) with its voxel model and icon (`tools/items/harpoon_line_art.py`).
- Barbed points can be ground from a bone splinter (recipe `bone_barbs`).
- `HarpoonLines`: a struck animal is held within the 15 m line, tires pulling at its end, is hauled in by holding right click, and can snap the line; letting go tears the head out; misses are hauled back.
- `HarpoonLineViews` draws the line; `request_haul_line` is forwarded in co-op.
- Field guide page "Harpoon on a line".
- No save version change: the new keys (`line_to`, `line_addr` on a player, `line` on an animal) are optional and old saves load as before.
- Tests: `tests/smoke_harpoon_line.gd` (18 checks).
