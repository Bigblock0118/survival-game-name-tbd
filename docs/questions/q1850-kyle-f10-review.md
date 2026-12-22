# Questions 1850 to 1859

Raised by reading Kyle's F10 reports of 2026-12-21 (asked for by Block; `docs/report/2026-12-21-kyle-f10-review.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1850. **Should F10 print its worst frames whole?** Kyle's steadier High run averages 80.5 FPS, but its 1% low is 25.9 FPS and its worst frame 122 ms.
      The report gives each part's worst frame on its own (the draw step's worst was 73.6 ms, the game tick's 20.3 ms, `EntityViews` 12.1 ms), so it can't say which parts made the same slow frame.
      Options: (a) **list the five slowest frames of the sweep with every part's time in each** (recommended: it names the culprit before anything is cut; benchmark code only); (b) leave the report as it is and find the spikes with probes here.
      **Answered by Block (2026-12-22, on a card): (a) F10 lists the five slowest frames of the sweep with every part's time in each.** Built in PR 440 (merged 2026-12-22; `FrameTimes.SLOWEST`).
1851. **Cut the shadow pass's draws on High?** In the same run, shadows off took the draw calls from 2,076 to 1,341, the engine's draw step from 7.8 to 4.8 ms and the graphics card from 9.3 to 7.0 ms: about a third of the draws and of the main thread's draw step.
      Options: (a) **wait for an F10 run on today's `main` (ground groups, shadow-only hidden chunks, joined far animals) and decide from it** (recommended: those PRs change the shadow pass too); (b) now stop small things (plants, tufts, items on the ground) casting shadows past a set distance; (c) leave shadows as they are.
      **Answered by Block (2026-12-22, on a card): (a) wait for an F10 run on today's main and decide from it; nothing changes in the shadow pass until then.**
