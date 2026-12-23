# Character customization, first draft (2026-12-23)

Asked for by Block (2026-12-23): "we need to add character customization".

- A look beside the male or female body: 6 skin tones, 6 hair colours, 4 hair styles (short, long, tied back, cropped), a beard (none, short, full) and 4 eye colours (`PlayerLook`, `PlayerHair`; `docs/design/character-look.md`).
- Set on the start screen's new Character page (kept in the settings file and given to your character the first time you play a world, yours or a host's) and in a world with Tab → Change look (`LookPicker`, `CharacterPage`).
- Saved with the player and seen by other players in co-op (`request_set_look`, forwarded from clients); your first-person hands take your skin tone.
- No save version change: a save without a look draws the old look and takes the start screen's look the first time it is played.
- Questions 3100 to 3102 (what is included, where it is set, what comes later); the draft builds the recommended answers.
- Tested: `smoke_character_look` (new), the full smoke suite and the boot test; preview `/mnt/project-files/previews/player/customization/character_looks_v1.png`.
