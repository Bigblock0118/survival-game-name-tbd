# Questions 900 to 909

Raised by the stutter pass (asked for by Block, 2026-12-19: "what can we do to reduce lag").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

900. **What next for lag, after the stutter pass?** Block chose "stutter and per-frame costs" first (2026-12-19), and that is built: see "Stutter pass" in `docs/roadmap/code-structure.md`.
     The rest of the ranked list is not chosen yet.
     Measured at the start point on Medium (160 m view): 4.3 million triangles in range, of which tall grass 1.6 million, the built trees (pine, spruce, elm, yew) 1.5 million with no lighter far version, the 20 nearest pack birches and oaks 0.6 million (about 30,000 each, all casting shadows) and the ground 0.5 million; the sun's shadow pass draws about a million more.
     Block's own F10 run (i7-12700F, RTX 4070, High, with the debugger attached) was held back by the main thread, not the graphics card: 38 FPS with 5.5 ms of render CPU and 8.2 ms of GPU time.
     Options: (a) **a clean F10 run from Block first** (started with `run_without_debugger.bat`, at his own resolution), then choose from its numbers (recommended: the debugger runs every worker thread's job one at a time, so that run can't say what the game costs him when played normally); (b) lighter far versions of the built trees and thinner tall grass far away, which changes how the distance looks a little; (c) an upscaling option (FSR) beside the render scale, for big screens like Block's 5160×2161; (d) go on with main-thread costs: the animals' step (about 1.3 to 2.7 ms a frame near a player) and a background region's entity placing (single columns up to about 35 ms).
     **Partly answered by Block (2026-12-19), after his clean F10 run** (44 FPS: GPU 10.4 ms, drawing CPU 5.3 ms, about 17 ms a frame unnamed): first make the F10 report say where each frame's time goes (built on branch `claude/f10-breakdown`), then rank the fixes from his next run.
     The choice of fix stays open until then.
     **Block's next run (2026-12-20, High):** 37 FPS, 27 ms a frame, 18.8 ms of it the engine's draw step (only 5.3 ms of that the renderer's own measured time), 8 ms the game's code; on Medium 75 FPS with a 10.2 ms draw step. Block chose to find which graphics setting costs it next (F10 tries each one, branch `claude/f10-settings`).
901. **The HUD meters' beat:** built as five times a second (0.2 s) for the meters and status badges, every frame for everything else on the HUD.
     Options: (a) **keep 0.2 s** (recommended: the meters move slowly, and it saves about 2 ms a frame); (b) every frame for the bars, 0.2 s only for their text and the badges, if the bars look steppy in play.
     **Answered by Block (2026-12-20): (a), keep 0.2 s.**
