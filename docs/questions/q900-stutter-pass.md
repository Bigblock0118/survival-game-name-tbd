# Questions 900 to 909

Raised by the stutter pass (asked for by Block, 2026-12-19: "what can we do to reduce lag").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

900. **What next for lag, after the stutter pass?** Block chose "stutter and per-frame costs" first (2026-12-19), and that is built: see "Stutter pass" in `docs/roadmap/code-structure.md`.
     The rest of the ranked list is not chosen yet.
     Measured at the start point on Medium (160 m view): 4.3 million triangles in range, of which tall grass 1.6 million, the built trees (pine, spruce, elm, yew) 1.5 million with no lighter far version, the 20 nearest pack birches and oaks 0.6 million (about 30,000 each, all casting shadows) and the ground 0.5 million; the sun's shadow pass draws about a million more.
     Block's own F10 run (i7-12700F, RTX 4070, High, with the debugger attached) was held back by the main thread, not the graphics card: 38 FPS with 5.5 ms of render CPU and 8.2 ms of GPU time.
     Options: (a) **a clean F10 run from Block first** (started with `run_without_debugger.bat`, at his own resolution), then choose from its numbers (recommended: the debugger runs every worker thread's job one at a time, so that run can't say what the game costs him when played normally); (b) lighter far versions of the built trees and thinner tall grass far away, which changes how the distance looks a little; (c) an upscaling option (FSR) beside the render scale, for big screens like Block's 5160×2161; (d) go on with main-thread costs: the animals' step (about 1.3 to 2.7 ms a frame near a player) and a background region's entity placing (single columns up to about 35 ms).
     **Partly answered by Block (2026-12-19), after his clean F10 run** (44 FPS: GPU 10.4 ms, drawing CPU 5.3 ms, about 17 ms a frame unnamed): first make the F10 report say where each frame's time goes (built on main), then rank the fixes from his next run.
     The choice of fix stays open until then.
     **Block's next run (2026-12-20, High):** 37 FPS, 27 ms a frame, 18.8 ms of it the engine's draw step (only 5.3 ms of that the renderer's own measured time), 8 ms the game's code; on Medium 75 FPS with a 10.2 ms draw step. Block chose to find which graphics setting costs it next (F10 tries each one, branch `claude/f10-settings`).
     **Block's High settings run (2026-12-20, after the trim pass):** 17.8 FPS, 56 ms a frame, 77 ms of `_process` in chunk meshes: every column the world filled looked through every camp for its lean-to (`Camps.stamp`, up to 0.65 s a frame); fixed with an index on main (High standing in the cloud probe 82 to 13 ms a frame once loaded). Of the settings, view distance 160 m (63 FPS) and shadows off did most; the other rows ran while meshing was still catching up, so they compare poorly.
     Block chose to fix the freezes next (2026-12-21): on main, the regions a High view needs are made behind the loading screen, and new beaver ponds fill a step a frame (High standing in the cloud probe 36 to 17 ms a frame, worst frame 2.3 s to 56 ms). Approved to follow: a CI frame-time check walking through new land, then one shared frame budget for background work.
     While that run is pending, Block chose to trim the game's own per-frame costs (2026-12-20): built on main (calm animals step ten times a second, question 902; HUD slots, load bar and minimap redraw only on change; still animals skip their node updates).
901. **The HUD meters' beat:** built as five times a second (0.2 s) for the meters and status badges, every frame for everything else on the HUD.
     Options: (a) **keep 0.2 s** (recommended: the meters move slowly, and it saves about 2 ms a frame); (b) every frame for the bars, 0.2 s only for their text and the badges, if the bars look steppy in play.
     **Answered by Block (2026-12-20): (a), keep 0.2 s.**
902. **How near should a calm wild animal step every frame?** Built as a first draft: a wild animal that is idle, walking or bedded, not bleeding and not a predator steps ten times a second once every player is more than 15 m away (`Animals.CALM_NEAR_M`, a boar also past 1.5 x its charge distance), like the far ones past 40 m (Kyle's question 1121).
     It still notices a player within a tenth of a second, and `EntityViews` eases its model between steps; alarmed, fleeing, charging or hunting animals step every frame as before.
     Measured standing at the start (cloud probe): the animals' step went from 1.46 to 0.60 ms a frame.
     Options: (a) **keep 15 m** (recommended); (b) 25 m, if a grazing animal's walk looks steppy at 15 to 25 m in play; (c) every frame again within 40 m.
     **Answered by Block (2026-12-21): (a), keep 15 m.**
903. **What frame rate should background work fill up to when no frame limit is set?** Block chose one shared budget filled up to the frame target (2026-12-21); built as 60 FPS (`FrameBudget.TARGET_FPS`), or the frame limit when one is set.
     Options: (a) **60 FPS** (recommended: new land comes in steadily, and a faster screen still gets the 3 ms floor); (b) the screen's refresh rate (on a 144 Hz screen that leaves little beyond the floor, so new land comes in slower); (c) a separate option in the graphics menu.
      **Answered by Block (2026-12-21, on a card): (c), a separate option in the graphics menu for the frame rate background work fills up to.** Built on main. `FrameBudget` reads `graphics/frame_target`.
