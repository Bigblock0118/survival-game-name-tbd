# Emote wheel position (2026-12-21)

Block's playtest on a 5160x2161 (21:9) screen: the emote wheel opened off the top right instead of round the crosshair.

- **Cause:** `EmoteWheel._ready` called `set_anchors_preset(PRESET_FULL_RECT)`, which changes the anchors but keeps the rect the control has at that moment (empty, because it was just created).
  The wheel was therefore a fixed offset short of the view; when the UI scale (HUD size times the screen factor) resized the view it fills, it ended up a small box near the top left instead of the whole view, so its middle (`size / 2`, where it draws) was far from the middle of the screen.
  The HUD's own root is built in `_init`, where the parent rect is still empty, which is why it never showed this.
- **Fix:** `set_anchors_and_offsets_preset(PRESET_FULL_RECT)`, so offsets are zero and the wheel follows the view.
- **Test:** `tests/smoke_emotes.gd` (`_wheel_placement`) adds a wheel to a view of one size, then resizes it through 1600x900, 1920x1080, 2560x1080, 3440x1440 and the 5160x2161 views at UI scale 0.75 to 2.0, and checks the wheel fills the view with its middle at the view's middle.
  It fails without the fix.
- Other full-rect controls (`DeathScreen`, `HurtEffects`, the start menu) set theirs in `_init`, or sit inside sized containers, so they are not affected.
