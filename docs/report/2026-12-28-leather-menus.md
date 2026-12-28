# One leather look on every menu (2026-12-28)

Asked for by Block, from the audit of the remaining gaps in movement, building, hunting, looks and sound that he passed on.

The audit named the dark flat panels, but those panels already drew the pack's leather (`UiStyle.leather` turns the old near-black colours into it).
What still looked like the engine's default were the headings, the switches, sliders and arrows, and menus with no icons.

- Headings: `UiStyle.title` (medallion, Merriweather in gold, brass rule) on the Esc menu, Options, the start menu's pages, the bug report and co-op panels; `UiStyle.heading` on the trade, woodpile and map panels.
- Buttons: `UiStyle.menu_button` puts a dark icon medallion on the Esc menu, main menu and death screen buttons.
- Controls: `UiStyle.theme` styles switches, tick boxes, sliders, drop-down and spin box arrows, scroll bars, popup highlight and rules.
- Art: `assets/ui/menu/`, drawn by `tools/ui/make_menu_art.py` ([provenance](../release/provenance/2026-12-28-menu-art.md)).

Not touched: the inventory screen and the crafting pick list, which other open branches are changing.
They already get the new controls from the theme; their headings follow once those merge.
