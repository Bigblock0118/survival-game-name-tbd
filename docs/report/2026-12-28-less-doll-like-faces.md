# Faces that don't look like dolls (2026-12-28)

Asked for by Block after seeing the painted people on their skeleton: "we need to improve the faces more they look too much like dolls".
Pull request 1180; plan in `docs/roadmap/character-models.md`, design in `docs/design/character-look.md`.

What made them doll-like was wide, bright eyes with a glint, round pink cheeks, red lips, even skin, a head as wide as it was tall, and hair and beards made of single slabs.

A first try with cheekbones, wrinkles, spots and a shaped nose went too far ("the faces are to realistic", Block, the same day), so it was simplified:

- **Eyes**: narrower, with a dim white and no glint; they still blink through `PlayerFace.set_blink`.
- **Shape**: a longer head with a flat front and cut edges, one block for the nose, one bar for each brow, and ears.
- **Skin**: flat, with a few broad patches of shade, no blush, and one line for the mouth.
- **Women** have a face of their own: less shade, a finer jaw, a longer lash and a lower lip.
- **Hair and beards** are a few broad locks with soft strands, and the mouth shows in every beard but the shaggy one.
- **The Wanderer's ash mark** is a faint smudge on the cheeks instead of a grey bar under each eye.

Nothing changes in the save, in what co-op sends or in the character creator's choices.

Checks changed on purpose: the eye check in `tests/smoke_people_paint.gd` reads both faces of `player_face.png`, and the sheet's list of parts has the woman's head.
