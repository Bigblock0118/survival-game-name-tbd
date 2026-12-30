# Art provenance: dreary menus and used models (2026-12-29)

- Pull request or commit: 1324
- Created by: Claude (Claude Sonnet 5.6, Claude Code cloud session) for Block
- Models, textures or icons: the menu and field guide frames in `assets/ui/` (panels, keycaps, slots, tabs, scroll bars, the guide page and the parchment menu sheet), and a wear effect on voxel models.
- Method:
  - `tools/ui/soot_ui_art.py`, the project's own script written by Claude, desaturates, darkens and speckles the existing frames with seeded random noise.
  - `tools/ui/make_menu_art.py` rebuilds the parchment menu sheet from the treated frame and page.
  - The wear on models is computed in `scripts/entities/voxel_pixel.gdshader`; it uses no picture files.
- Third-party sources: none added. The frames come from Block's UI art pack, already in the game.
- Reference images: none.
