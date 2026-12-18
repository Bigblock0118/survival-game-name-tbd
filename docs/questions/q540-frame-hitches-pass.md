# Question 540

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the frame hitches pass (2026-12-18):

540. **What next for lag?** The worst hitches are fixed (see "Frame hitches pass" under Code structure).
     Options: (a) stop here and play-test; (b) move chunk column fills and a new region's entities fully off the main thread (a larger rework of `VoxelWorld` filling, so no frame waits on the generator); (c) measure the GPU side on Block's machine (draw calls, shadow distance, grass and tree counts) and tune the graphics presets from it.
     Recommended: (a) then (c), and (b) only if walking still stutters.
     **Answered by Block (2026-12-18): (a) then (c):** stop here and playtest, then measure the GPU side on Block's machine and tune the graphics presets; (b) only if walking still stutters.
