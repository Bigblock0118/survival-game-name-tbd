# Footsteps from CC0 recordings, their own slider, bear sounds (2026-12-21)

Asked for by Block (2026-12-21, on cards: question 1300 swap the generated footsteps for CC0 recordings, 1301 their own volume slider, 1333 badgers and bears get their own sounds).
Branch `claude/project-thread-8u8s2w`, draft pull request.

- Footsteps: all 30 files in `assets/sounds/footsteps/` (10 surfaces x 3 variants) are now cut from CC0 recordings on Freesound instead of generated.
  Steps are found and cut by the new `tools/audio/cut_footsteps.py` (footfall detection, hiss gate, trim, fade, levelled by whole-file loudness with the peak capped at 0.8); swimming strokes use `cut_recording.py` with its new `--rms` option.
  `sh tools/audio/build_footsteps.sh SRC_DIR` rebuilds them, and `assets/sounds/footsteps/SOURCES.md` lists each recording and its author.
  Surfaces, gaits, strides and the per-surface loudness are unchanged (Block: keep surfaces, sneak and sprint as they are).
- Own slider: `GameSettings` has a `Footsteps` bus (`BUS_FOOTSTEPS`) and the option row `sound/footsteps` (default 100%, after Effects); `Footsteps` plays on that bus, and a cave's echo (`Ambience.apply_echo`) rings on it as on the Effects bus.
  The Animals and Music rows now show a percent sign like the others (they showed a bare number).
- Bears: new `bear_growl` (two recordings, picked at random), `bear_roar` and `bear_huff` replace the borrowed boar sounds (`data/sound.json`), from two CC0 recordings; the bear's playback pitch went from 0.55 to 0.95, since the real growl is already deep.
  Credits in `assets/sounds/animals/SOURCES.md`.
- Badgers: no CC0 badger call exists on Freesound (the only CC0 badger recording is a badger eating), so they still borrow the boar's snort and the fox's yelp; Block chose to keep the placeholder (question 1431).
- Nothing was heard by ear (this session cannot play audio): cuts were checked by their waveforms and the loudness numbers; Block then heard previews of every footstep surface and the bear and approved them (questions 1430 and 1432).
- Tests: `tests/smoke_footsteps.gd` (the Footsteps bus and slider, recorded files present and not generated), `tests/smoke_options_sound.gd`, `tests/smoke_cave_sound.gd` (the echo reaches the Footsteps bus), `tests/smoke_animal_sounds.gd` (bear sounds).
- Left: nothing open; the badger keeps its placeholder sounds (question 1431).
