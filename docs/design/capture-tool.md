# Capture tool for trailer shots

A developer tool, not part of the game, that films smooth camera shots of the real game for trailers and short clips (asked for by Block, 2026-12-23: "Auto-capture tool on your PC", after the promotion research; first draft on branch `claude/project-thread-aj2uqt`, pull request 614).
It lives in `tests/capture/` because Godot can't load scripts under `tools/` (its `.gdignore`), and `tests/` is left out of the Windows export like `tools/`.

## What it does

`tests/capture/capture_shots.gd` boots `main.tscn` (a new world from the default seed, like the walk test), picks a look on the character creator without saving it, and waits for loading to end.
It then turns the game into a camera: the HUD, the first-person hands, the aim outline and the action feedback are hidden every frame; the player flies with input off; survival is frozen; autosave never fires; the clock is paused and set by the tool; the graphics preset is applied without writing the settings file.
For each shot it finds the shot's spot, builds the land and views round it behind a black screen, stages any props, sets the season, hour and weather, waits `--hold` seconds (2) for grass, plants and rain to settle, then flies the camera along the shot's path.
Between shots the screen is black, so a batch is one video with black gaps.

## Recording

Godot's Movie Maker renders every frame at a fixed rate however long it takes, so the video never stutters even where the game runs slowly ([Godot docs: creating movies](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html)).

The video size is set in an `override.cfg` file in the project folder (or beside the exported game), not with `--resolution`.
On Godot 4.8 Movie Maker writes frames at the project's window size (1600 x 900) whatever `--resolution` says, so a 480 x 270 window came out as a blurred 1600 x 900 movie (seen 2026-12-23).
With the viewport stretch mode in `override.cfg`, the game renders at the given size even where it is bigger than the screen, so vertical video works on a landscape monitor:

```
[display]
window/size/viewport_width=1080
window/size/viewport_height=1920
window/stretch/mode="viewport"
```

Use 1920 and 1080 for wide video.
Delete `override.cfg` after recording: it changes the game's window for every run (`.gitignore` keeps it out of commits).
The tool prints a warning when the window and the movie size differ.

```
godot --path . --write-movie D:/clips/batch1.avi --fixed-fps 60 -s res://tests/capture/capture_shots.gd -- --shots=river_flyover,camp_dusk_orbit
```

- Give an absolute output path: a relative one lands inside the project folder.
- `.avi` is MJPEG with the game's sound (up to 4 GB a file); a `.png` path writes a lossless frame sequence and a WAV.
- The tool writes `<movie>.shots.json` beside it: the frame rate and each shot's first and last frame in the movie (counted from 0), date and hour, for cutting the batch into clips (the black gaps also mark them).
- Without `--write-movie` it plays the shots on screen in real time, for a quick look.
- `--stills=DIR` saves the first, middle and last frame of each shot as PNG instead of moving, to check a shot list quickly (on a machine without a graphics card, at a small resolution, this is the only practical check: about a minute a frame on lavapipe).
- Other options: `--shots=a,b` (only these, in this order), `--list=PATH` (another shot list), `--preset=N` (0 Low, 1 Medium, 2 High; High when left out), `--hold=S`.

## Shot list

`tests/capture/shots.json`, one object per shot:

- `name`, `spot`, `seconds` (all needed).
- `spot`: where the shot is framed, found in the default world when first used.
  `spawn` (the start point, forward is -z), `camp` (level open grass with trees close behind; forward points at the trees), `river` (on a flowing river with water downstream; forward is downstream), `pond` (a dry treeless bank of still water; forward looks across it), `cave` (a cave mouth with level ground in front; forward points into the cave).
- `keys`: the camera path, each key an eye and a point to look at in the spot's frame: `f` metres along forward, `s` to the right, `u` above the ground there; `lf`, `ls`, `lu` the same for the look-at point.
  Keys are spaced evenly over the shot and joined with a Catmull-Rom curve (`capture_path.gd`).
  One key holds the camera still (a time-lapse).
- `orbit` instead of keys: `r`, `deg`, `start_deg` (0 = behind the spot), `u`, `lu`, `lf`, `steps`.
- `ease`: 1 (default) starts and ends gently; 0 moves at an even speed.
- `season` (spring, summer, autumn, winter) and `season_frac` (how far into it, 0.3 when left out); `time` (an hour, or sunrise, sunset, noon, midnight) and `offset_h`.
- `timelapse_h`: game hours that pass over the shot; otherwise the clock runs at its natural rate.
- `weather`: a debug preset (clear, cloudy, rain, heavy_rain, storm, snow, gale); clear when left out.
- `fov` (70 when left out); `clear_trees`: take away trees between the camera and what it looks at (staging only, nothing is saved).
- `clear_path` (on unless set false): take away trees within 4.5 m of the camera's path where it flies lower than 28 m, so it never passes through a crown.
- `heights`: `ground` (default) measures `u` and `lu` from the ground under each point; `spot` measures them from the spot's own floor, for shots under a rock roof (the cave mouth), where the top of the ground is the hill above. Props follow the same choice.
- `props`: `{"kind": "fire", "at": [f, s], "stage": "fuel"}` or `{"kind": "item", "item": ID, "count": N, "at": [f, s]}`.

`tests/smoke_capture_shots.gd` checks that the list reads, every shot can be filmed and names are used once, and that the path maths starts, ends and eases as it should.

## Limits of this first draft

- Shots are camera moves over the world; actions (knapping, felling, pouring bronze) are still recorded by playing, with OBS.
- Lightning can't be placed: strikes come from the weather's own schedule, so `storm` shots catch them by chance.
- Lying snow depends on the simulated winter; a winter shot holding `snow` weather shows falling snow but may not show deep lying snow.
- Spots are found in the default world; another seed finds other places, and a generation change can move them.
