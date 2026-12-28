# Inventory screen polish and new layout

Asked for by Block, 2026-12-28: "I like the current style, it just needs polishing", then "make it so the hotbar is at the bottom of the menu, the inventory items directly above it, and the text at the top", simpler to read, with small pictures and the exact data.
The look is today's; only the inventory screen changed (the tech tree and the HUD are separate work).

## What changed

- The screen ran off the window: on `main` a85df746 it was 976 px tall in a 1600x900 window with nothing hovered, and 1129 px at 1920x1080 with a stone axe hovered.
  It now fits both without scrolling in that test, and scrolls in a smaller window or with an unusually long description (`scripts/ui/fit_scroll.gd`).
- Layout: your figure top left; in the middle what there is to read, then your slots with the hotbar at the very bottom; the item details down the right side.
- The slots you carry things in are bigger (76 px), and the thin drop strip is a 128 px "Drop item" square; letting go of a drag off the screen drops too.
- With big packs, pouches or an open box the slots draw smaller and an open box takes the words' place.
  Whatever still doesn't fit scrolls in the pack's or box's own list, so later packs of any size keep the hotbar on screen; tried up to 80 slots.
- Time, season, weather, wind, temperature and shelter are tiles with a small picture, the short answer and the exact figures (`scripts/ui/glance_bar.gd`; the pictures are `GlanceIcons`, shared with the HUD).
- Your body in exact figures, calories and nutrition included (`scripts/ui/vitals_sheet.gd`).
- The full shelter needs and the working-out of an item's quality are behind buttons.
- Slots on this screen show the painted icon alone; the cut-off name under it is gone, and the whole name shows on hover.
  The HUD's slots are unchanged.
- Guide and tip text that named the old "Surroundings" panel now names what is there.

## Not done

- No change to panel frames, colours or slot styles.
- Not tried with a real controller.

## Checks

- `tests/smoke_inventory_fit.gd` is new; it drags a stack for real, off the screen and onto the panel.
- `tests/smoke_ui_style.gd`: the check that surroundings and goals sit under all the inventory's columns now expects what is acting on you and the goals side by side, beside the details.
- `tests/smoke_pad_picker.gd`: the controller check now opens the screen in a 1920x1080 window, since the hotbar at the bottom is scrolled out of the tiny test window.
