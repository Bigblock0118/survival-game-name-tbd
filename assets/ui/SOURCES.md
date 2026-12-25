# UI art

All files here come from Block's UI art pack `survival_ui_art_v01` (2026-12-17, original artwork made for this game; the zip is in the project files under `ui_art/`). `tools/ui/import_ui_art.py` copies them in at the size the game draws them: panels, slots, keycaps, chips and guide buttons at half size, meter tracks and fills at 3/8, the guide binding and page at 0.6, icons at a quarter (32 px). `UiStyle.MARGINS` holds each piece's nine-patch margins at that size. The guide plates (`assets/guide/smokehouse_cutaway.png`, `wild_grains.png`, `primitive_tools.png`, `foraged_food.png`) and the fonts (`assets/fonts/`: Open Sans, Apache 2.0; Merriweather, SIL OFL) come from the same pack.

## Title screen

- `title.ogv` and `title.png`: Block's campfire video (sent 2026-12-19, 736 by 384, 6 s), made into a 4 s seamless loop by cross-fading its last 2 seconds into its first 2, with no sound, as Ogg Theora (the format Godot plays); `title.png` is the loop's first frame.
  Made with ffmpeg: `xfade=transition=fade:duration=2:offset=2.0417` over the clip from 2 s on and its first 2 s, then `-an -q:v 8 -g:v 64`.
- `title_logo.png`: drawn by `tools/ui/make_title_logo.py` (Merriweather Bold, after Block's title mockup).

## Gamepad buttons

- `pad/xbox_*.png` and `pad/ps_*.png`: gamepad button pictures for the button prompts (controller support), drawn as 16 px pixel art and saved at 32 px by `tools/ui/pad_glyphs.py` (original, made for this game; Block approved the preview, 2026-12-24).
