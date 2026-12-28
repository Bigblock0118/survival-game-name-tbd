# Faces that don't look like dolls (2026-12-28)

Asked for by Block after seeing the painted people on their skeleton: "we need to improve the faces more they look too much like dolls".
Pull request PRNUM; plan in `docs/roadmap/character-models.md`, design in `docs/design/character-look.md`.

What made them doll-like was wide, bright eyes with a glint, round pink cheeks, red lips, even skin, a head as wide as it was tall, and hair and beards made of single slabs.

- **Eyes**: narrower, sunk under a brow ridge, with a dim white and no glint; they still blink through `PlayerFace.set_blink`.
- **Shape**: a longer head with cheekbones, mouth and chin, a nose with a bridge and wings, and ears.
- **Skin**: lines, spots and dirt that differ from side to side, no blush, lips close to the skin's colour.
- **Women** have a face of their own: lighter lines and brow, a finer jaw, fuller lips.
- **Hair and beards** are locks with painted strands, and the mouth shows in every beard but the shaggy one.
- **The Wanderer's ash mark** is a faint smudge on the cheeks instead of a grey bar under each eye.

Nothing changes in the save, in what co-op sends or in the character creator's choices.

Checks changed on purpose: the eye check in `tests/smoke_people_paint.gd` reads both faces of `player_face.png`, and the sheet's list of parts has the woman's head.
