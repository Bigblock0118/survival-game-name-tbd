# Title screen: campfire video, logo and smooth shading (2026-12-19)

Branch `claude/project-thread-18r4ii`. Question 751 (Block).

- The start screen plays Block's campfire video behind the menu as a seamless loop (`assets/ui/title.ogv`, with `title.png` as its still), with the camera panning gently side to side and the picture dimmed like his mockup.
- The title is a logo picture after Block's mockup, "Stone" in stone and "Embers" glowing (`assets/ui/title_logo.png`, drawn by `tools/ui/make_title_logo.py`).
- The line under it now reads "From the Stone Age onward." (Block).
- The menu's shading is one smooth gradient; the old stacked rectangles showed as steps over a picture.
- On the main page the menu sits a little higher so the fire shows below it.
- The video has no sound: the looped sound track made Godot hang while opening the file, so it was left out.
- Tests: `smoke_start_menu` checks the shading, the title picture and video, the logo, and that the pan is slow and always covers the window.
  No save format change.
