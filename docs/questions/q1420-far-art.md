# Questions 1420 to 1429: far plant sprites, seed heads and far trees

Raised while building Block's answers to questions 1122, 1151 and 1152 (2026-12-21; branch `claude/project-thread-3sr0jy`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1420. **How far out should the built trees be drawn from their parts?** Built: pine, spruce, elm and yew are drawn from their parts within 60 m of the camera and as a baked far view beyond (`EntityViews.BUILT_NEAR_M`, handed over by a dither over 14 m).
     Options: (a) 60 m (as built); (b) 90 m, nicer but about half the saving; (c) 40 m, a bigger saving but the change shows more.
     Recommended: (a). Decided by Block (2026-12-21, on the previews card: "Build all three", with a 60 m hand-over).
1421. **Should the far evergreens show their spring shoots?** Near, pine, spruce and yew show lighter spring shoots (`season_spring_shoot`); the baked far views are one fixed look, so they don't.
     Options: (a) leave it, the shoots are small from 60 m (as built); (b) bake a second set for spring and switch with the season.
     Recommended: (a).
      **Answered by Block (2026-12-21, on a card): (a), leave it; the far evergreens keep one fixed look.**
1422. **Should ripe wild grain be easier to tell from the grass now?** Seed heads are purple-brown, so the straw gold of ripe einkorn and barley stands alone in a meadow.
     Options: (a) leave the grain colours as they are; (b) make ripe grain a little more golden still.
     Recommended: (a).
      **Answered by Block (2026-12-21, on a card): (b), make ripe grain a little more golden.** Not built yet: an art change, shown to Block as a preview before it goes in; sent to the coordinator.
1423. **Are the new far plant sprites too dim beside the old ones?** They are baked from the voxel models in the colours a model has in the world (the 0.66 `VoxelItems.SEEN` dimming), so they match the near model and may be a little darker than the painted sprites were.
     Options: (a) keep, near and far match (as built); (b) brighten the far sprites about 10%.
     Recommended: (a).
      **Answered by Block (2026-12-21, on a card): (a), keep; near and far match.**
