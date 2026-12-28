# Faces that don't look like dolls (2026-12-28)

Asked for by Block after seeing the painted people on their skeleton: "we need to improve the faces more they look too much like dolls".
Pull request 1180; plan in `docs/roadmap/character-models.md`, design in `docs/design/character-look.md`.

Two tries came before this one: shaped, wrinkled faces (Block: "the faces are to realistic") and plainer ones ("closer but still looks wrong, use vintage story as reference").
Vintage Story was looked at in public screenshots, for the look only: its people have a box for a head, large eyes under a heavy lid, thick brows, hardly any nose, a flat mouth and hair in big squares.
None of its files, textures or models are used.

- **Head**: a plain box; the chosen jaw changes only its foot.
- **Eyes**: large and square, mostly pupil, under a dark lid wider than the eye; they still blink through `PlayerFace.set_blink`.
- **Brows, nose and mouth**: two thick blocks a brow, a small low block and a flat bar. The four noses still differ, by less than before.
- **Skin and hair**: big plain squares; `PlayerModel.TILE_SHARE` lets only part of the skin's and hair's tile show, so light hair has no brown blotches.
- **Hair and beards**: straight tufts with a fringe cut in steps, and the mouth shows in every beard but the shaggy one.
- **Face paint** on the cheeks sits a little lower, clear of the larger eyes.
- **The Wanderer's ash mark** is a faint smudge on the cheeks instead of a grey bar under each eye.

Nothing changes in the save, in what co-op sends or in the character creator's choices.

Checks changed on purpose: the eye check in `tests/smoke_people_paint.gd` reads both faces of `player_face.png`, and the sheet's list of parts has the woman's head.
