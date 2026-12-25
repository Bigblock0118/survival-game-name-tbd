# Recorded animal sounds, four clips each (2026-12-24)

Asked for by Kyle: animal noises from real animal recordings, with four different clips per sound so they don't repeat.

- Every recorded animal sound now picks at random from four clips (`files` in `data/sound.json` "animals" "sounds"), 138 clips for 35 sounds, cut from 115 Freesound recordings whose own pages say CC0 (Block's choice, question 790).
- The clips are Ogg Vorbis, 22 050 Hz mono (2.1 MB in all, against 4 MB of WAV before); `AnimalSounds.load_sound` takes `.ogg` before `.wav`.
- `tools/audio/animal_clips.json` lists each clip's recording, author, licence and cut; `tools/audio/build_animals.py` downloads, cuts, encodes and writes the table in `assets/sounds/animals/SOURCES.md`.
- The fox's yelp is a recording now (it was generated); the aurochs bellows with cattle recordings (question 3444).
- New sounds ready for animals in open pull requests: `seal_call`, `gull_call`, `puffin_call`, `dolphin_call`.
- No CC0 recording found: goat snort, hare scream, beaver tail slap, hare bounding and the badger stay generated or borrowed; the hare's thump has two clips (one recording holds only two thumps). Question 4800 asks about credited CC-BY recordings for them.
- Picked by title and checked by spectrogram and level, not by ear: question 4801 asks Block or Kyle to listen.
- Tests: `smoke_animal_sounds` checks four distinct Ogg clips per recorded sound (two for the thump) and that the generated ones remain.
