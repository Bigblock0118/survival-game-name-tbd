# Empty trade window (2026-12-23)

Kyle opened the trade window with one of a band's people and saw a tall dark panel with nothing in it.

- Cause: the window sized itself to its minimum size the moment it opened, before its first layout.
  Its last line, the wrapping hint, had no width yet and measured itself one word a line, so the window opened about 3,500 px tall and centred, with the title, both lists and the buttons far above the screen.
- Fix: the hint line gets the box's width up front, and `TradePanel._fit` shrinks the window to what it holds and centres it, once on opening and again after layout.
- Check: `tests/smoke_settlements.gd` opens a real `TradePanel` and checks it is under 900 px tall and lists both sides (3,452 px before the fix, 592 px after).
