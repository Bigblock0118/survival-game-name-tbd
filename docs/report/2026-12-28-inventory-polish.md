# Inventory screen polish

Asked for by Block, 2026-12-28: "I like the current style, it just needs polishing".
The look is today's; only the inventory screen changed (the tech tree and the HUD are separate work).

## What changed

- The screen ran off the window: on `main` a85df746 it was 976 px tall in a 1600x900 window with nothing hovered, and 1129 px at 1920x1080 with a stone axe hovered.
  It now fits both without scrolling in that test, and scrolls in a smaller window or with an unusually long description (`scripts/ui/fit_scroll.gd`).
- The item details stand the full height on the right, with the other sections beside them.
- Weather and shelter text are two columns, "Surroundings" and "Shelter and camp".
- Section headings and the hovered item's name use the heading font.
- Slots on this screen show the painted icon alone; the cut-off name under it is gone, and the whole name shows on hover.
  The HUD's slots are unchanged.
- Empty wear slots and belt loops say what goes in them in the middle, and the drop strip is quieter.

## Not done

- No new art, no change to panel frames, colours or slot styles.
- Not tried with a real controller.

## Checks

- `tests/smoke_inventory_fit.gd` is new.
- `tests/smoke_ui_style.gd`: the check that surroundings and goals sit under all the inventory's columns now expects them under the gear columns, beside the details.
