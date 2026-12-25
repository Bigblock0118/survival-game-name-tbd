# Title video recorded from the game

Asked for by Block (2026-12-24, "We will replace it to avoid risk"), after a check of xAI's terms found its pages disagree on whether the Grok-made title video could ship with a credit or needed permission.

- The start screen's campfire video (`assets/ui/title.ogv`) and its still (`assets/ui/title.png`) are now filmed in the game itself on Block's PC (RTX 4070, High preset), with nothing from the old clip.
  It shows a stone-ringed fire burning on an autumn night at the default world's `camp` spot, a stack of firewood beside it and the wood behind, from a still, low camera; the menu's own slow pan and dimming do the rest, as before.
  The fire sits left of centre and low, so it shows beside the menu column instead of behind the buttons.
- 1280 by 720 at 30 frames a second (the old clip was 736 by 384), a 6 s seamless loop, no sound, Ogg Theora, about 300 KB; the still is the loop's first frame.
- The shot is `title_campfire` in `tests/capture/shots.json`.
  New: `tests/capture/loop_frames.gd` turns a recorded frame sequence into a seamless loop that Godot's Movie Maker writes straight to Ogg Theora (no ffmpeg needed), and `tools/ui/ogg_video_only.py` drops the silent sound track Movie Maker always adds.
  Steps to film it again: `docs/design/capture-tool.md`, "The title screen loop".
- The loading screen draws the same video, so it changes too.
- Docs: the asset register lists the video under what our own code makes, the Steam AI disclosure draft no longer lists it, and the register notes that the promo drafts in `docs/promotion/` may show the old clip.

Checked: the video plays and loops under the real start menu past its 6 s end with no hang (screenshots at 1, 3.5, 6.9 and 13 s); the loop's last frame is the recording's frame just before its first (compared pixel by pixel).
No game code changed.
