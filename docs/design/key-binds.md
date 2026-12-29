# Changeable keys

Asked for by Block, 2026-12-28 ("Keys can't be changed. This is a bigger job."); first draft on main (pull request 1059).

- `KeyBinds` (`scripts/core/key_binds.gd`) holds every action a key does in play (`ACTIONS`: walking, hands, looking, the hotbar slots there are (1 to 8) and the rest) with the key the game always had as its default.
  Game code asks for the action, never the key: `KeyBinds.held("use")` for a held key, `KeyBinds.is_press(event)` with `KeyBinds.action(event)` or `KeyBinds.hit(event, "use")` for a press, `KeyBinds.hotbar_slot(event)` for a number.
  `tests/smoke_key_binds.gd` fails when `main.gd`, `player.gd`, `spectator.gd`, the emote wheel or the trade and woodpile panels read a key directly.
- A new action is one row in `ACTIONS` with a default key no other action has.
- What stays fixed: left and right click and the wheel, Esc, Enter, the arrow keys in menus, F1 to F10, the field guide's search keys, the map's page keys, the numbers on the emote wheel, and Shift or Ctrl held with a click or another key (Shift+E, Ctrl+Q).
- Left and right click are to become changeable too (Block, question 105902, 2026-12-29); not built yet.
  Those last are read as `event.shift_pressed` or `Input.is_key_pressed(KEY_SHIFT)`, as before.
  Because Shift and Ctrl change what other keys do, only the walking actions can sit on them: Ctrl on "set down" would set down everything each time.
- The wheel button and the two side buttons of a mouse can take an action too (a code below zero is minus the mouse button's number).
- A key already in use swaps places with the one it replaces, so no action loses its key (Block, question 105901, 2026-12-29).
- The keys are the player's own setting, in `user://settings.cfg` under `[keys]`, only the changed ones, by name.
  They are never in the save and never sent in co-op.
  A line that makes no sense leaves the default; a key named twice stays with the player's choice, and the other action shows "not set".
- The screen is Esc → Options... → Keys (`KeysTab`, `scripts/ui/keys_tab.gd`): click an action's key, press the new one; Esc or a click leaves it as it was.
  While it waits it takes the key before anything else does.
  "Reset keys" puts every key back, and so does the menu's own "Reset to defaults".
- **Text goes on naming the default keys.**
  Hints, tips, messages and guide pages write "press E" as before, and the key is swapped where the text is shown, as `PadPrompts` does for a gamepad: `KeyBinds.words` for text, `KeyBinds.badge` for a key badge, and `KeyBinds.label` or `KeyBinds.tooltip` for a label or tooltip set once, which then follows a later change.
  `PadPrompts.words` calls `KeyBinds.words` while no gamepad is in use, so text that goes through it needs nothing more.
  A single capital is not always a key ("I am cold", "in a V", "20 C"), so `words` looks at the words round it; only moved keys are ever changed.
  Guide pages written in a gamepad's button names are left alone (`KeyBinds.PAD_PAGES`).
- **A gamepad follows.** `data/controls.json` names the default keys, and `PadInput._send` sends the key that action is on now (`KeyBinds.moved_code`), so X still interacts after E has moved.
  A Shift or Ctrl inside a chord (`Shift+mouse_right`) stays the real one.
- Keys are compared by what is printed on them (`keycode`), as before, so on a French keyboard the walking keys can be set to ZQSD.
