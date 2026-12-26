# Controller: menu buttons fixed (2026-12-25)

Block tried pull request 834 with a real controller in a test build (2026-12-25): play, the controls and the prompts worked, but the pad didn't press menu buttons.

Two causes, both in `PadInput`, and neither seen by the headless tests, which run at a 100% HUD with no screen:

- Keys the pad sent carried the pad's own device id (7101). Godot 4.8's built-in `ui_accept`, `ui_up` and the other menu actions match only the keyboard's id (`InputEvent.DEVICE_ID_KEYBOARD`, 16), so the D-pad's arrows and A's Enter did nothing in menus.
  Keys now carry the keyboard's id, and PadInput tells its own keys apart by remembering the ones it sent.
- Clicks were placed at the cursor's position in the 2D view, but events sent through `Input` are in window pixels, and the HUD size (`UiScale`, 133% on a 1440p screen) scales the view.
  A click landed up and left of the cursor and missed the button under it. Clicks are now placed through `Viewport.get_final_transform()`.

Also, with nothing focused, the first D-pad press now focuses the button nearest the cursor, since Godot's arrows and Enter do nothing until a control has focus.

New checks in `tests/smoke_pad_input.gd`: the D-pad's arrow and A's Enter are `ui_down` and `ui_accept`; a click at a 133% HUD lands at the cursor in window pixels; the D-pad focuses the button under or nearest the cursor, never a hidden or greyed-out one; a key the pad sent keeps the pad's prompts.
A probe outside the repository also pressed real buttons through Godot's input at a 150% content scale, by stick click and by D-pad and A.
No save version change.
