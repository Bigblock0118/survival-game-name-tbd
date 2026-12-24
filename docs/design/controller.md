# Gamepad and controller

First draft (stage 1 of `docs/roadmap/controller-support.md`; asked for by Block, 2026-12-24).

- `PadInput` (`scripts/core/pad_input.gd`) is one node under the root, added by the start screen and by `main` (`PadInput.ensure`), kept across scene changes and running while paused.
- It turns the pad into the keys and mouse buttons the game already reads, sent through `Input.parse_input_event`: a pad button sends its key's press when it goes down and the release when it comes up, so `Input.is_key_pressed` and every key handler see it as typed.
  Every hold (E, the left button, R, B) and every Shift or Ctrl rule works with the pad with no change to the scripts that read keys.
  Shift and Ctrl on a made key event follow what is held, as on a keyboard.
- The layout is `data/controls.json`: a `play` table while the mouse is captured, a `menu` table while the cursor is shown, and a `play_layer` table used while the `layer_button` (View) is held; a tap of the layer button alone sends its own `play` binding.
  A button's release always sends what its press sent, even if the layer or the mode changed in between.
  `PadInput.check` names anything in the file that isn't a pad button, a key Godot knows by name or a mouse button; the smoke test runs it.
- Sprint and sneak are toggles (Block, question 83402): L3 (`toggle_sprint:Shift`) holds Shift from one click until the next or until the left stick comes back to the middle, R3 (`toggle:Ctrl`) holds Ctrl from one click to the next; both let go when a menu opens, so Shift or Ctrl don't change clicks there.
  While sprinting Shift is down, so X then acts as Shift+E (a stack's worth off a pile), as it does on the keyboard.
- The layout is Block's choice (question 83400).
- Triggers count as buttons, pressed at `trigger_press` and let go below `trigger_release`.
- Sticks have a round dead zone (`dead_zone`), rescaled so movement starts from zero at its edge (`PadInput.shape`).
- While playing, the left stick is read by the player as analog walking (`PadInput.with_stick`, also the spectator's flying): keys win when one is down.
  The right stick is sent as mouse motion, turning `look_rad_s` a second at full tilt whatever the mouse sensitivity is (the player's invert Y applies to it), so the emote wheel and the craft list follow it as they follow the mouse.
- In menus the left stick moves the cursor (`cursor_px_s`, warping the mouse), the right stick scrolls (`scroll_per_s` notches), the D-pad sends the arrow keys, B and Start send Esc, and A clicks at the cursor, or presses Enter when the D-pad was used since the stick last moved.
- Raw pad events are marked handled before the GUI sees them, so Godot's own pad focus moves don't double the arrow keys; the pad used last is the one read.
- Unplugging the pad lets go of everything it held.
- Steam Input presents any controller as an Xbox-style pad, so the same layout works through Steam with no Steam code; an action manifest would need a Steamworks plugin (stage 5 of the roadmap file).
