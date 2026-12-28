# Controller hotbar wheel and inventory picking (2026-12-28)

Asked for by Block: with a controller, players still had to move a cursor around the hotbar and inventory.

- Hold LB or RB for the hotbar wheel; a tap still steps.
- The D-pad jumps between inventory slots; A picks up and puts down, X splits or puts one down, LB or RB sends across, B puts back.
- F1 has a controller page, and View and Menu open it from the pad.

No save format or seed change. No new art.
Checks: `tests/smoke_pad_picker.gd`; `tests/smoke_pad_input.gd` now uses F2 as the key no pad button sends, since F1 has one.
Not tried on a real pad.
