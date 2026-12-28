# UI look: leather HUD, parchment guide (decided by Block, 2026-12-17)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

After the playtest Block asked for a preview of new textures for the UI, field guide and HUD.
Of three mockups (A: tanned hide and bark, B: dark leather and parchment, or keeping the flat look) he chose **B: a dark leather HUD and menus, and a parchment field guide** (decided by Block).

- **Block's art pack (2026-12-17):** Block then sent `survival_ui_art_v01` (leather panels with brass corners, slot and keycap states, meter tracks and per-meter fills, icons, a leather binding and parchment page for the guide, four guide plates, and Open Sans with Merriweather).
  It is used as given, scaled to the sizes the game draws it by `tools/ui/import_ui_art.py` (the original zip is in the project files, `ui_art/`).
- **Built (first draft, branch `claude/ui-theme-leather`):** `UiStyle` (`scripts/ui/ui_style.gd`) holds the colours (the pack's palette), fonts (Open Sans for text, Merriweather for titles; licences beside them in `assets/fonts/`), the nine-patch margins of each piece in `assets/ui/` and two Themes.
  `UiStyle.theme()` goes on the root window and on the HUD's layer (`HUD._ready`, `UiStyle.apply_layer`), so every button (keycaps), field, list, tab and popup in every menu follows; `HUD.panel_style` returns the leather panel, so all panels follow (a tinted warning panel stays flat).
  Inventory slots draw the slot states (normal, hover, selected, disabled).
  Survival meters have their icon and own coloured fill; the stage colour (fine, started, hard) moved from the bar onto the reading beside it.
  Status badges and messages are small leather plates, action keys are keycaps.
  The field guide is a parchment page in a leather binding (`UiStyle.paper_theme()`): ink text, brown links, a gold search highlight, gold index tabs; the smokehouse, wild foods, wild plants and tool pages show Block's four plates.
  Checks in `tests/smoke_ui_style.gd` (art present and bigger than its corners, Themes, contrast at least 7:1 for text and 4.5:1 for links and dim ink, plates on their pages).
- **Readable inventory (asked for by Block, 2026-12-17):** the Tab panel's Surroundings and Current goals moved out of the narrow worn column into a row across the whole panel under the three columns, side by side; reading text (Surroundings, goals, item details) is 14 px with a little line spacing, details read from the top, and the panel never opens above the top of the screen.
  Checks in `tests/smoke_ui_style.gd`.
- **Partly built / next step:** the pack's other pieces not used yet: the separate hotbar and interaction panels and their layout from Block's mockups (status top left, guide on the right with the HUD still visible), status chip icons (warmth, shelter), and the closed-book cover.
- **One look on every menu (asked for by Block, 2026-12-28, from the audit of the remaining gaps he passed on; first draft on main (pull request 1157)):** the Esc menu, Options, the start menu, the death screen, the bug report and co-op panels open with a heading in Merriweather gold over a brass rule.
  Their main buttons carry a dark icon medallion, an item slot's inset with a glyph on it (`UiStyle.menu_button`, `UiStyle.title`, `tools/ui/make_menu_art.py`), the same inset the tech tree puts its icons on.
  Switches, tick boxes, sliders, drop-down arrows, scroll bars and rules are the leather theme's own, so every panel in the game gets them.
  Dark leather is the default, with a switch for parchment (Block, 2026-12-28, answering question 115701): Options → Accessibility → Menu look puts the menus on a parchment page in a leather cover (`MenuSkin`, `scripts/ui/menu_skin.gd`); the HUD and inventory stay leather.
  A new menu takes both looks by calling `MenuSkin.dress` in place of setting its own panel box.
  Next step: the inventory screen's title and the crafting pick list's title get the same heading in a small follow-up after pull request 1161 (both keep the leather panel; the inventory must still fit 1600x900, `tests/smoke_inventory_fit.gd`).
