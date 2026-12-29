# Controller support

Asked for by Block, 2026-12-24: "Could we implement controller support, I know it would be feasible with steam input."

## Where it starts

Before this work the game read only the keyboard and mouse.
`project.godot` had no input actions: about 130 places across 16 scripts read keys and mouse buttons directly (`Input.is_key_pressed(KEY_E)`, `event.keycode == KEY_TAB`, `MOUSE_BUTTON_LEFT`).
Holding a key matters in many places (hold E to pick up, pump bellows or make camp; hold the left button to work; hold R to mark a map; hold B for the emote wheel), and Shift and Ctrl change what a key does.

## Plan, in stages

Each stage is its own pull request, so a pad can be tried after each one.

1. **The pad drives the keys and mouse the game already reads** (first draft on main, pull request 834; Block tried it on a real pad, 2026-12-26: "controller works now", after the menu fix of 2026-12-25).
   `PadInput` (`scripts/core/pad_input.gd`) turns a gamepad into the same key and mouse button presses, held as long as the pad button is held, so every hold, Shift and Ctrl rule above works with a pad without touching the 16 scripts.
   The left stick walks with analog speed and the right stick looks; in menus (cursor shown) the left stick moves the cursor, A clicks, the D-pad moves like the arrow keys and B backs out like Esc.
   The layout, dead zones, look speed and cursor speed are in `data/controls.json`.
   Block kept the proposed layout (question 83400) and chose toggles for sprint and sneak (question 83402), both 2026-12-24.
   This is also how Steam Input will reach the game at first: Steam shows any controller to the game as an Xbox-style pad, so the same layout works through Steam with no Steam code.
2. **Button prompts.**
   Hints, the target box's right-click line and the field guide say "X" or "RT" instead of "E" or "left click" while the pad was the last thing used, switching back on the keyboard.
   They follow the pad: Xbox letters for Xbox pads and Steam Input, PlayStation shapes for PlayStation pads (decided by Block, question 83401, 2026-12-24).
   First draft on main, pull request 834 (`PadPrompts`): the target box draws the button pictures, and hints, tips, messages and the field guide name the buttons.
   The F1 controls list has the pad's buttons on pages of their own (stage 3), as the field guide's "Playing with a controller" page does.
3. **Hotbar and inventory by pad** (first draft on main, pull request 1060; asked for by Block, 2026-12-28).
   Holding LB or RB opens a hotbar wheel pointed with the right stick (a tap still steps), and in the inventory the D-pad jumps from slot to slot, with A picking a stack up and putting it down.
   The F1 list has controller pages, opened from the pad with View and Menu together.
   Not tried on a real pad yet; questions 106001 and 106002.
   Fixes from the outside code review (asked for by Block, 2026-12-28): prompts show the chord that works, more text follows the pad, L3 holds Shift standing still, B while sneaking sets down one thing and View + D-pad down the whole stack.
4. **Options: rebinding and pad settings.**
   Look speed, invert Y for the pad, dead zones, and rebinding the pad layout from Options.
   Keyboard rebinding: first draft on main (pull request 1059; asked for by Block, 2026-12-28: "Keys can't be changed"): the key reads are named actions (`KeyBinds`), Esc → Options... → Keys changes them, texts and badges show the chosen key, and the pad follows a moved key (`docs/design/key-binds.md`; Block, questions 105901 and 105902, 2026-12-29: a used key swaps, and left and right click are to become changeable, not built yet).
   Still to do here: the pad's own look speed, invert Y, dead zones and layout.
5. **Steam Input.**
   A Steam Input action manifest (named game actions Steam can show and rebind in its own overlay) needs the Steamworks API, which means a plugin such as GodotSteam.
   That is a proposal for Block or Kyle when the game is on Steam (plugins are allowed when necessary, Block, 2026-12-24), not part of these stages.

Aim assist stays off.

## Questions

Questions 83400 to 83402 in `docs/questions/q83400-controller.md` are answered (Block, 2026-12-24).

## Right click picks up (Block, 2026-12-26; pull request 928)

Block: "right click should be the pickup item key bind", chosen on a card as "Pick up items everywhere", and "shift right click would be the place to craft option".
A right click aimed at a thing lying on the ground picks it up (`RightClick.picks_up`, then the same path as E); Shift+right click keeps the old right click.
Decided (Block, question 92802, 2026-12-29): E is to stop picking up ground items; not built yet, so E still does.
On the pad, the layer button (back) held with LT sends Shift+right click (a chord in `data/controls.json`, which `PadInput._send` now reads); LT alone is a right click.
First draft on main (pull request 928); questions 92801 and 92802 are answered (Block, 2026-12-29).
