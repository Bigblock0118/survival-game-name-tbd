# F6 debug menu: fitting the screen

Block's screenshot (2026-12-28) showed the F6 menu's Player page wider than a 2576 x 1080 screen and cut off on both sides.
Each row of buttons was a plain `HBoxContainer`, so a long row (the travel buttons, with the "LOOK BUILD" jumps in a test build) set the whole panel's width, and nothing kept the panel inside the screen.

How `DebugMenu` (`scripts/ui/debug_menu.gd`) fits now:

- A row of buttons is an `HFlowContainer`: its buttons wrap onto the next line when the menu is narrower than the row, so a new button never widens the menu.
- The pages sit in a `ScrollContainer`, so a screen smaller than a page scrolls it, both ways, instead of letting the menu run off the edge.
- The long wrapped notes (`_wide_label`) are at most 900 px wide and never wider than the screen minus 64 px.
- The menu is as big as its tallest page needs, never bigger than 94 % of the screen, and stays centred.
  It never opens smaller than it last did, so it opens in the same place on every tab.
  A page on a hidden tab never lays itself out, so the first open shows each page once, unseen (`_cycle_from`), to learn its real height.
  A resized window fits the open menu again.
- The Items page (`SpawnPanel`) has no fixed width: its item preview drops under the form on a screen too narrow for both.

A new button goes in a row made with `_row`, never in its own `HBoxContainer`, and a new long note is made with `_wide_label`.
`tests/smoke_debug_menu_fit.gd` checks the menu opens fully on screens from 640 x 480 to 2576 x 1080.
