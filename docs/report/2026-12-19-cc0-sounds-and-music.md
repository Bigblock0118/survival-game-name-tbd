# Animal recordings and background music (2026-12-19)

Asked for by Block after the animal sounds playtest (2026-12-19): the generated animal sounds were placeholders to be improved with free public-domain (CC0) recordings (question 790), and he asked for background music with them, plus Music volume and Music frequency sliders.
Branch `claude/project-thread-npgq1i` (second pull request, after PR 260).
Block heard every recording cut and all 12 music pieces as previews and approved them all.

## What the player hears

- Animals now sound like real animals: 43 cuts from CC0 field recordings on Freesound (wolves, foxes, red and roe deer, boars, goats, sheep, ducks, geese, grouse, fish, hooves and paws).
- Twelve calls have two or three recordings and one is picked at random each time, so a fox or a wolf doesn't bark or yelp the same way twice in a row.
- Five sounds with no CC0 recording found stay generated for now: fox yelp, goat snort, hare scream, beaver tail slap and the hare's bounding.
- Background music: a quiet piece now and then, with gaps of about 10 to 20 minutes between them and the first after a few minutes; it comes about twice as often at dawn and dusk.
  Pieces are chosen to fit the time of day and season (no wintry piece on a summer morning) and the last two don't repeat.
- Options > Sound has **Music** (volume) and **Music frequency** (shorter or longer gaps; 0 turns music off).

## How it works

- `MusicPlayer` (`scripts/audio/music_player.gd`), made by `Ambience` as its child, on the new `Music` bus; rules are static (`gap_scale`, `phase`, `next_gap_s`, `pick`), numbers and the track list in `data/sound.json` "music", checked at startup by `MusicPlayer.validate`.
- Two new rows in `GameSettings.OPTIONS`: `sound/music` and `sound/music_often`.
- `AnimalSounds.files_of` gives a sound's recordings (`files` in `data/sound.json` "animals" "sounds", or the sound's own file).
- Recordings are cut by `tools/audio/cut_recording.py` (numpy and ffmpeg: trim, spectral-gate noise cleaning, fades, level); `assets/sounds/animals/SOURCES.md` lists each file's recording, author and cut settings.
- The 12 music pieces are from OpenGameArt, all CC0, stored as Ogg Vorbis at a shared loudness (about 18 MB), listed with authors and links in `assets/music/SOURCES.md` and in `data/sound.json`.

## Tested

- `tests/smoke_music.gd` (step `smoke_music`, after `smoke_animal_sounds`): gap rules and the frequency scale, time of day, picking (fits, no repeats, every part of the day in every season has a piece), the data check, the settings and bus, and the node starting and finishing a piece.
- `tests/smoke_animal_sounds.gd` gained checks for the recordings' lengths and the random variants.

## Left

- Questions 791 to 793 stay open (own animal slider, seasonal calls, distant howls).
- CC0 recordings for the five generated sounds, if any turn up.
