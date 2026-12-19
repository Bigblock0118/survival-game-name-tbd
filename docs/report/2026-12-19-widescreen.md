# Wide and big screens (2026-12-19)

Asked for by Block (2026-12-19): "is there anything we can do to make the game display better on widescreen?"
Block plays on a 21:9 screen of 5160×2161 pixels (Windows scaling 155%).
Branch `claude/project-thread-qtobof`.

## What was wrong

- Nothing stretched: the HUD already anchors to the screen edges and the camera keeps its vertical angle, so a wider screen shows more to the sides.
- The interface was drawn at a fixed pixel size laid out for a window about 900 pixels high, so on Block's 2161-pixel-high screen everything showed at under half its intended size.
- The clock, meters and messages sit at the far left edge and the minimap, tips and captions at the far right, out in side vision on an ultrawide screen.
- The field of view slider is the vertical angle, so its 75° default is 108° wide on 16:9, 122° on 21:9 and 140° on 32:9, and nothing said so.
- The game opened in a 1600×900 window, a small box on a big screen.

## What the player sees

- On a screen taller than 1080 pixels the whole interface grows with the screen (1440p 135%, 4K 200%), and HUD size adjusts it on top.
  It follows the window when it is resized or goes fullscreen.
  Esc → Options... → Accessibility → "Bigger HUD on big screens" turns it off.
- Accessibility → "HUD width": Full screen (default), 21:9 (ultrawide) or 16:9.
  On a wider screen the left and right panels keep inside a centred box of that shape; the hotbar and the crosshair box were already centred.
- The field of view row reads, for example, "75° (122° wide)" for the current screen.
- A first start in a window on a big screen opens a bigger 16:9 window (at most 85% of the screen), centred.
  A window the player has resized is left alone.

## How it works

- `UiScale.factor_for` = HUD size × `UiScale.screen_factor(window height)` (1.0 up to `BASE_HEIGHT` 1080, then height / 1080 in 5% steps, at most 3×); `UiScale.apply` sets it as the root window's content scale and connects the window's `size_changed` once (window meta `ui_scale_watch`).
- `GameSettings.hud_inset(vs)` gives the inset for the option `accessibility/hud_width`; `HUD._process` places the edge panels inside it.
- `GameSettings.fov_wide` and `screen_aspect` give the FOV row's width.
- `UiScale.fit_window` (from `GameSettings.apply_window`, windowed) grows a window still at the project's 1600×900 by `fit_size`.

## Tests

- New smoke step `smoke_widescreen` (`tests/smoke_widescreen.gd`): screen factors, the off switch, resize keeps the scale, starting window sizes, the FOV width, HUD insets, and a HUD in a 2520×900 view keeping its edge panels inside the 16:9 box with the hotbar centred.

## Open

- Questions 880 to 883 (`docs/questions/q880-widescreen.md`).
