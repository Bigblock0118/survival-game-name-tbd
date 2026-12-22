# Questions 1910 to 1919

Raised by reading the GMKtec M8's F10 reports of 2026-12-22 (asked for by Block; `docs/report/2026-12-22-m8-f10-review.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1910. **How should the shadow pass get cheaper on integrated graphics?** On the M8 (Radeon 660M) the shadow pass drew about 8 million triangles and took half the graphics card's time: shadows off took Medium from 37 to 19 ms a frame and High from 50 to 29 ms, and Medium then ran at 30.9 FPS instead of 21.7.
      The Shadow distance option doesn't cut it (100 m to 60 m saved nothing), and a low sun draws about 1.7 times as many shadow triangles as the noon sun.
      Options: (a) **stop chunks and models well past the shadow distance casting into the sun's shadow map, on every preset** (recommended: the shadows a player sees nearby stay the same, apart from the longest low-sun shadows reaching in from far away; measure it on the M8 and Kyle's PC before deciding more); (b) one shadow split instead of two on Medium, so the map is drawn once a frame instead of twice (shadows look blurrier far away); (c) Medium turns shadows off on integrated graphics; (d) leave shadows as they are and let players turn them off.
      Question 1851 (the shadow pass's draws on High) is the same cut seen from Kyle's PC; one answer can cover both.
      **Answered by Block (2026-12-22, on a card): (a) far things stop casting.** Ground and models well past the shadow distance stop drawing into the shadow map; nearby shadows look the same, and only long low-sun shadows from far away go.
      Built and measured on branch `claude/project-thread-7tsbfp-shadows` (`ShadowReach`), not merged: done so that nearby shadows stay the same, it saves almost nothing (`docs/report/2026-12-22-far-shadows.md`); question 1950 asks what next.
1911. **Should F10 write down the game hour and the sun's height?** The shadow pass's cost depends on the sun's height (about 1.7 times as many triangles at 7° as at 47°), and a report doesn't say when in the game day it was run, so a morning run and a midday run can't be compared.
      Options: (a) **print the game hour, the sun's height and the shadow pass's triangles and draws (shadows on minus off) in the report** (recommended: benchmark code only, no change to the picture); (b) also hold the clock at a set hour during the sweep, so every run is measured with the same sun; (c) leave the report as it is.
      **Answered by Block (2026-12-22, on a card): (a) print them.**
      Built in PR 440 (merged 2026-12-22): the F10 report prints the game day and hour and the sun's height at the start and end of the sweep, the shadow pass's draws and triangles, and a "Shadow cost" line (`docs/design/benchmark.md`).
1912. **Should the game start on Low on integrated graphics?** A new player starts on Medium, which ran at 22.7 FPS on the M8 (with the debugger attached) and is held under 30 by the graphics card; Low has no shadows.
      Options: (a) **on the first start, a computer whose graphics card is integrated starts on Low, any other on Medium; the player can change it as now** (recommended: Godot says whether the card is integrated); (b) always Medium, as now; (c) a short test on the first start picks the preset by measured frame rate.
      **Answered by Block (2026-12-22, on a card): (a) Low on integrated graphics, Medium otherwise.**
      Built in PR 445 (merged 2026-12-22): `GameSettings.first_preset` (`docs/design/options-and-sound.md`).
