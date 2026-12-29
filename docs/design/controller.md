# Gamepad and controller

First draft (stage 1 of `docs/roadmap/controller-support.md`; asked for by Block, 2026-12-24).

- `PadInput` (`scripts/core/pad_input.gd`) is one node under the root, added by the start screen and by `main` (`PadInput.ensure`), kept across scene changes and running while paused.
- It turns the pad into the keys and mouse buttons the game already reads, sent through `Input.parse_input_event`: a pad button sends its key's press when it goes down and the release when it comes up, so `Input.is_key_pressed` and every key handler see it as typed.
  Every hold (E, the left button, R, B) and every Shift or Ctrl rule works with the pad with no change to the scripts that read keys.
  Shift and Ctrl on a made key event follow what is held, as on a keyboard.
- The layout names the default keys; a key the player has moved is sent as the one they chose (`KeyBinds`, `docs/design/key-binds.md`).
- The layout is `data/controls.json`: a `play` table while the mouse is captured, a `menu` table while the cursor is shown, and a `play_layer` table used while the `layer_button` (View) is held; a tap of the layer button alone sends its own `play` binding.
  A button's release always sends what its press sent, even if the layer or the mode changed in between.
  `PadInput.check` names anything in the file that isn't a pad button, a key Godot knows by name or a mouse button; the smoke test runs it.
- Sprint and sneak are toggles (Block, question 83402): L3 (`toggle_sprint:Shift`) holds Shift from one click until the next or until the left stick comes back to the middle after a walk (clicked standing still it stays down, so Shift with X or a trigger works there too; 2026-12-28), R3 (`toggle:Ctrl`) holds Ctrl from one click to the next; both let go when a menu opens, so Shift or Ctrl don't change clicks there.
  Sneaking by R3 is not Ctrl held with another button: B then sets down one thing as always, and layer + D-pad down (`Ctrl+Q`) sets down the whole stack (2026-12-28).
  While sprinting Shift is down, so X then acts as Shift+E (a stack's worth off a pile), as it does on the keyboard.
- The layout is Block's choice (question 83400).
- Triggers count as buttons, pressed at `trigger_press` and let go below `trigger_release`.
- Sticks have a round dead zone (`dead_zone`), rescaled so movement starts from zero at its edge (`PadInput.shape`).
- While playing, the left stick is read by the player as analog walking (`PadInput.with_stick`, also the spectator's flying): keys win when one is down.
  The right stick is sent as mouse motion, turning `look_rad_s` a second at full tilt whatever the mouse sensitivity is (the player's invert Y applies to it), so the emote wheel and the craft list follow it as they follow the mouse.
- In menus the left stick moves the cursor (`cursor_px_s`, warping the mouse), the right stick scrolls (`scroll_per_s` notches), the D-pad sends the arrow keys, B and Start send Esc, and A clicks at the cursor, or presses Enter when the D-pad was used since the stick last moved.
- With nothing focused, the first D-pad press focuses the button nearest the cursor (the one under it first; `PadInput.focus_target`), since Godot's arrow keys and Enter do nothing until a control has focus.
- Keys the pad sends carry the keyboard's device id (`InputEvent.DEVICE_ID_KEYBOARD`): Godot 4.8's `ui_accept`, `ui_up` and the other built-in actions match only it, so with the pad's own id Enter and the arrows did nothing in menus (Block's first pad test, 2026-12-25).
- Clicks the pad sends are placed in window pixels (`Viewport.get_final_transform`): the HUD size scales the 2D view (`UiScale`, 133% on a 1440p screen), and a click sent at the view's own cursor position landed up and left of the cursor, missing the button under it (same test).
- Raw pad events are marked handled before the GUI sees them, so Godot's own pad focus moves don't double the arrow keys; the pad used last is the one read.
- Unplugging the pad lets go of everything it held.
- Button prompts follow the pad (stage 2; Block, question 83401): `PadPrompts` (`scripts/ui/pad_prompts.gd`).
  PadInput marks the mouse events it makes with its own device id (`SYNTH_DEVICE`) and remembers the key events it sent (`_own`), so a key, a click or a real mouse move by hand hands the prompts back to the keyboard, and a pad button or stick takes them for the pad (`PadPrompts.active`); a warped cursor's own motion event doesn't count.
  The style is read from the pad's name: PlayStation pads (DualShock, DualSense, PS3 to PS5) get PlayStation pictures and names, anything else (Xbox pads, Steam Input's virtual pad) Xbox ones (`PadPrompts.style_of`).
  Which button sends each key comes from `data/controls.json` (`PadPrompts.key_map`, chords on the layer button and toggles included), so a changed layout changes the prompts.
  The target box's key badges draw the button pictures (`PadPrompts.badge`, from the key the hint helpers already write: "E", "Hold LMB", "Shift+RMB", "W / S"); a key no pad button sends keeps its key.
  Hint, tip, message and field guide text names the buttons (`PadPrompts.words`): only words the text marks as keys change (a click word or "the left mouse button", a key after press, hold or tap, a key before its verb as in "H skips", a key in brackets, WASD, Tab and Esc), so "I" or "A" in a sentence stay.
  Text shown to a player goes through `PadPrompts.words`, never `KeyBinds.words` alone, which knows only the keyboard; a line whose keys do something else in a panel (the pick list, the inventory, watching after death) writes its own pad line.
  A chord one button sends whole (`Shift+mouse_right`) is shown as that button ("View + LT").
  The hint helpers and guide text keep writing keys; the swap is where they are shown, so the target-hint golden check is unchanged.
  The pictures are 16 px pixel art saved at 32 px in `assets/ui/pad/` (`xbox_*` and `ps_*`), drawn by `tools/ui/pad_glyphs.py` (Block approved the preview, 2026-12-24).
- Steam Input presents any controller as an Xbox-style pad, so the same layout works through Steam with no Steam code; an action manifest would need a Steamworks plugin (stage 5 of the roadmap file).

## Hotbar and inventory (stage 3; Block, 2026-12-28)

- A tap of a `hotbar_wheel` button (LB, RB) sends its own binding when it comes up; held for `hotbar_hold_s` it opens `HotbarWheel` (`scripts/ui/hotbar_wheel.gd`, built by `WorldStart.panels`).
  The right stick points at a slot and keeps it when let go, and does not turn the view meanwhile; releasing the button holds that slot through `Player.select_slot`, so through `GameAuthority.request_select`.
  B, a panel or menu opening, sleep, death or unplugging the pad closes it with what was held kept.
  Where the wheel may not open (`Main._can_emote` says when), a long press is still a step.
- In an open inventory `InventoryPad` (`scripts/ui/inventory_pad.gd`, a child of the panel) takes the D-pad: `PadInput` warps the cursor to the next slot, drop zone or button that way instead of sending an arrow key, and A clicks there instead of pressing Enter.
  With nothing under the cursor the D-pad goes to the held slot, and the cursor starts there when the panel opens with the pad in use.
  When the screen is too small to show everything, the D-pad scrolls its next spot into view.
- The pad's click on a slot picks the stack up and a second puts it down (move, merge or swap, through the panel's `_on_dropped`), so nothing is held down.
  It acts as the button comes up, so holding A or RT and moving the stick still drags.
  A with a picked-up stack off the inventory screen drops it, as dragging it off does (Block, 2026-12-28).
  Carrying, X puts one down and B (Esc) puts the stack back; LB or RB (the `PageUp` and `PageDown` they already send) is Shift+click.
  While carrying, the slots light and dim as for a mouse drag (`DragHints`).
  Only clicks with `PadInput.SYNTH_DEVICE` are read, so the mouse drags as before.
- F1 has two controller pages (`PadHelp`, `scripts/ui/pad_help.gd`), made from `data/controls.json` with the pad's button names; they are last, or first while the pad is in use, and View and Menu together open F1.

- A binding can be a chord such as `Shift+mouse_right`: its keys go down first and come up last, as a keyboard does it (`PadInput._send`; Block, 2026-12-26).
  `PadInput.binding_ok` wants every part of a chord to be a real key or mouse button.
  Layer + LT is Shift+right click, which places or lays where plain right click (LT) now picks up what lies on the ground.
