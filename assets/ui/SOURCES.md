# UI art

All files here come from Block's UI art pack `survival_ui_art_v01` (2026-12-17, original artwork made for this game; the zip is in the project files under `ui_art/`). `tools/ui/import_ui_art.py` copies them in at the size the game draws them: panels, slots, keycaps, chips and guide buttons at half size, meter tracks and fills at 3/8, the guide binding and page at 0.6, icons at a quarter (32 px). `UiStyle.MARGINS` holds each piece's nine-patch margins at that size. The guide plates (`assets/guide/smokehouse_cutaway.png`, `wild_grains.png`, `primitive_tools.png`, `foraged_food.png`) and the fonts (`assets/fonts/`: Open Sans, Apache 2.0; Merriweather, SIL OFL) come from the same pack.

## Title screen

- `title.ogv` and `title.png`: a campfire at night recorded from the game itself (Block, 2026-12-24: replaced the earlier AI-made clip "to avoid risk"), 1280 by 720, 30 frames a second, a 6 s seamless loop with no sound, as Ogg Theora (the format Godot plays); `title.png` is the loop's first frame.
  Filmed with the capture tool's `title_campfire` shot (`tests/capture/shots.json`; the default world's `camp` spot, an autumn night, a staged fire) on Block's PC, as 8 s of PNG frames; the loop cross-fades the last 2 s into the first 2 and was written by Godot's own Movie Maker, its Vorbis track then dropped (`tests/capture/loop_frames.gd` and `tools/ui/ogg_video_only.py`; steps in `docs/design/capture-tool.md`).
  No AI image or video model, and no outside footage: only the game's own render.
- `title_logo.png`: drawn by `tools/ui/make_title_logo.py` (Merriweather Bold, after Block's title mockup).

## Gamepad buttons

- `pad/xbox_*.png` and `pad/ps_*.png`: gamepad button pictures for the button prompts (controller support), drawn as 16 px pixel art and saved at 32 px by `tools/ui/pad_glyphs.py` (original, made for this game; Block approved the preview, 2026-12-24).
