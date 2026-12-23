# Character customization, first draft (2026-12-23)

Asked for by Block (2026-12-23): "we need to add character customization"; Block chose the look plus height and build (question 3200 b), chosen once per world and then locked (question 3201 b), a creator "easy to understand" in the game's style, and more beards and styles, "especially a long shaggy beard".

- A look beside the male or female body: 6 skin tones, 6 hair colours, 8 hair styles (short, long, tied back, cropped, shaggy, braids, top knot, shaved), 7 beards (none, stubble, moustache, goatee, short, full, long shaggy), 4 eye colours, 5 heights and 3 builds (`PlayerLook`, `PlayerHair`, `PlayerFace`; `docs/design/character-look.md`).
- Eyes now have a white, a coloured iris and a pupil, with brows in the hair colour.
- The character creator opens the first time a player is in a world (new world, first co-op join, older save): the body turnable on the left, labelled buttons and colour swatches on the right in the leather panel, Random look and Start (`CharacterCreator`, `LookPicker`). After Start the look is locked for that world.
- Saved with the player and seen by other players in co-op (`request_set_look`, forwarded from clients); your first-person hands take your skin tone.
- No save version change: a save without a look draws the old look, and its player chooses one the next time the world is played.
- Open: question 3202 (what comes later) and 3203 (whether height and build change play; looks only for now).
- Tested: `smoke_character_look` (new), the face check over every style and beard, the full smoke suite, the boot test and the walk test; previews in `/mnt/project-files/previews/player/customization/`.
