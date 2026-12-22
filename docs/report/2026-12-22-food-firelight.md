# Food on a fire no longer blocks its light (2026-12-22)

Kyle found that food on a fire's spit blocked the firelight: the room went dark around a narrow strip, and the meat itself was drawn black.
The fire's light sat 0.5 m over the pit, the same height as the spit, so it was inside the food: every face of the meat pointed away from it, and with firelight shadows on the food's shadow covered the room.

- Food on a fire and the spit cast no shadow (`CookViews.build`).
- While fish or meat hangs on the spit, the fire's light sits at 0.3 m, under the spit (`CookViews.light_y`, used by `FireMeshes._fire_light`); otherwise it stays at 0.5 m.
- Look only: no save, data or co-op change.

Tests: a new check in `smoke_cook_views` (shadows off, light height with and without spit food); that step passes alone (46 passed, 0 failed).
