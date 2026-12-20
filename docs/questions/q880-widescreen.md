# Questions 880 to 889

Raised by the wide and big screen pass (asked for by Block, 2026-12-19: "is there anything we can do to make the game display better on widescreen?").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

880. **The height the interface grows from:** built as 1080 pixels, so 1080p and smaller screens look as they did, 1440p shows the interface at 135% and Block's 5160×2161 screen at 200%, before HUD size.
     Options: (a) **keep 1080** (recommended: nothing changes for players on 1080p); (b) grow from 900, the window size the interface was laid out at, so 1080p grows to 120% too.
     **Answered by Block (2026-12-20): (a), keep 1080 as the height the interface grows from.**
881. **The HUD width default:** built as full width, with 21:9 and 16:9 as choices in Accessibility.
     Options: (a) **keep full width as the default** (recommended: it is what every player has now, and ultrawide players can pick 21:9 or 16:9); (b) default to 16:9, so the corner panels on any wider screen start near the middle.
     **Answered by Block (2026-12-20): (a), keep full width as the default.**
882. **The window on first start:** built as windowed, with the 1600×900 starting window grown on big screens (to at most 85% of the screen, still 16:9).
     Options: (a) **keep windowed** (recommended for now: easy to move to another screen and to the debugger); (b) start in borderless fullscreen, which Godot's own guide suggests for games on high-DPI screens.
     **Answered by Block (2026-12-20): (a), keep the first start windowed.**
883. **The field of view slider:** built as the vertical angle (what the camera uses, 60-100°) with how wide that is on the current screen beside it, "75° (122° wide)".
     Options: (a) **keep the vertical slider with the width shown** (recommended: the same setting looks the same on any screen shape); (b) make the slider the horizontal angle at 16:9, as many games label it, and work out the vertical angle from it.
     **Answered by Block (2026-12-20): (a), keep the vertical slider with the width shown.**
