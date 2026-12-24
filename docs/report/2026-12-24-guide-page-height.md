# Field guide pages fill the window (2026-12-24)

Found in Block's Stone Age playtest on his PC (finding 20, ultrawide 3440 x 1440, High): each field guide page showed only a short strip at the top of the guide window, pictures were cut off by the Previous and Next buttons, the search results list was clipped, and the lower two thirds of the window stayed empty.

## Cause

The row holding the page list and the page (`cols` in `GuidePanel.setup`) had no vertical expand flag, so the guide's main box gave it only its minimum height: about 356 px for the list and 260 px for the page text, whatever the window size.
`fit_screen` (question 3003) made the guide 85% of the screen, but the extra height went to nothing.
It was the same on every screen shape (1280 x 720 to ultrawide), not only Block's; a big window just made it obvious.

## Fix

`cols.size_flags_vertical = SIZE_EXPAND_FILL`: the list and the page now take the whole height below the top row, and the page text box grows to it.

## Checks

`tests/smoke_guide.gd` lays the guide out (each container placing its children, as the next frame would) on 1280 x 720, 1920 x 1080, 2560 x 1080, 2580 x 1080 (a 3440 x 1440 ultrawide at the interface's 133%) and 1280 x 1024, and checks that the page text and the list fill the guide's height and stay inside it.
On main all five failed (page 260 px high in a guide 612 to 918 px high); with the fix the step passes 103 of 103.
No save version change.
