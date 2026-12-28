# One leather look on every menu (2026-12-28)

Asked for by Block, from the audit of the remaining gaps in movement, building, hunting, looks and sound that he passed on.

The audit named the dark flat panels, but those panels already drew the pack's leather (`UiStyle.leather` turns the old near-black colours into it).
What still looked like the engine's default were the headings, the switches, sliders and arrows, and menus with no icons.

- Headings: `UiStyle.title` (medallion, Merriweather in gold, brass rule) on the Esc menu, Options, the start menu's pages, the bug report and co-op panels; `UiStyle.heading` on the trade, woodpile and map panels.
- Buttons: `UiStyle.menu_button` puts a dark icon medallion on the Esc menu, main menu and death screen buttons.
- Controls: `UiStyle.theme` styles switches, tick boxes, sliders, drop-down and spin box arrows, scroll bars, popup highlight and rules.
- Menu look (Block's answer to question 115701): dark leather by default, parchment from Options → Accessibility.
  `MenuSkin.dress` gives a menu both, and inks the light colours a menu set on its own labels; the character creator and the trade, woodpile and map panels take it too.
- Art: `assets/ui/menu/`, drawn by `tools/ui/make_menu_art.py` ([provenance](../release/provenance/2026-12-28-menu-art.md)).

The new switches, tick boxes and slider knob are as tall as the engine's, so Options still fits a 1600x900 window at 100% text (866 px, 16 more than before, for the heading).
At 150% text Options is taller than that window, as it was before this change.

Not touched: the inventory screen and the crafting pick list.
They already get the new controls from the theme; their titles take the same heading in a small follow-up after pull request 1161, and both keep the leather panel.
