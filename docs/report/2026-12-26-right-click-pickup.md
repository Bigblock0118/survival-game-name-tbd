# Right click picks up (2026-12-26, pull request 928)

Asked for by Block: right click is the pick-up key, and Shift+right click is the place option.
A right click on a thing lying on the ground now goes the way E does (`RightClick.picks_up`, `Player._place`); everything else about right click is unchanged, and Shift+right click keeps all of it.
The target box names right click for picking up, the F1 help and the first-day hints follow, and E still works (question 92802).
On the pad, back (held) + LT sends Shift+right click through a new chord form in `data/controls.json` (`PadInput._send`).
Tests: `tests/smoke_right_click_pickup.gd`, a pad check in `tests/smoke_pad_input.gd`, and the target-box golden file written again (pickup lines read RMB).
Open: 92801 (food or a throwing stick in hand, aimed at a ground item) and 92802 (E).
