# F6 debug menu fits the screen (2026-12-28)

Asked for by Block with a screenshot: the Player page of the F6 menu ran off both sides of a 2576 x 1080 screen.
It happens on `main` too, not only in the test build: every row of buttons was a plain `HBoxContainer`, so the longest row set the panel's width.

- Rows of buttons now wrap (`HFlowContainer`), the pages scroll, and the panel is limited to the screen (`docs/design/debug-menu.md`).
- The Items page's preview drops under its form on a narrow screen.
- New check `tests/smoke_debug_menu_fit.gd`.
- Pictures taken with the game's own UI theme under software rendering (colour and fonts as in game, speed not): 2576 x 1080, 1280 x 720, 800 x 600 and 640 x 480, every page.
