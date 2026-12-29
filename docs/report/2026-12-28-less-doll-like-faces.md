# Faces that don't look like dolls (2026-12-28)

Asked for by Block after seeing the painted people on their skeleton: "we need to improve the faces more they look too much like dolls".
Pull request 1180; plan in `docs/roadmap/character-models.md`, design in `docs/design/character-look.md`.

Two tries came before this one: shaped, wrinkled faces (Block: "the faces are to realistic") and plainer ones ("closer but still looks wrong, use vintage story as reference").
Vintage Story was looked at in public screenshots, for the look only: its people have a box for a head, large eyes under a heavy lid, thick brows, hardly any nose, a flat mouth and hair in big squares.
None of its files, textures or models are used.

- **Head**: a plain box; the chosen jaw changes only its foot.
  It is fitted to the body, narrower and a little lower than it was, with hair, beards and hats to match (Block, on a version with a wider head: "the heads look out of proportion").
- **Eyes**: small and soft, with no dark outline (Block, on a version with larger ones: "eyes are too big/defined"); they still blink through `PlayerFace.set_blink`.
- **Brows, nose and mouth**: two blocks a brow, a small low block and a flat bar. The four noses still differ, by less than before.
- **Skin and hair**: big plain squares; `PlayerModel.TILE_SHARE` lets only part of the skin's and hair's tile show, so light hair has no brown blotches.
- **Hair and beards**: straight tufts with a fringe cut in steps, and the mouth shows in every beard but the shaggy one.
- **Face paint** on the cheeks sits a little lower, clear of the eyes.
- **The Wanderer's ash mark** is a faint smudge on the cheeks instead of a grey bar under each eye.

- **Mood**: colours drained and darkened, and soot in clumps on skin and clothes, most at hands, feet and hems (Block: "an overall dreary industrial feel").

- **Block's first brief for a "gritty, weathered industrial survival style"** added planes, furrows and a shaded mouth; Block then asked to "strip out the overly realistic portrait anatomy", so the face is now clean matt skin with soft shading only, heavy flat eyelids, straight relaxed brows, a flat mouth and a plain block of a nose.
- **Block's reference sheet**: the features now sit on its grid of two-texel cells, in its Style B: eyes and brows spanning most of the face, a short forehead and nose, a flat mouth six cells wide, one muted corner on each eye's outer side, a fringe in wide locks, and skin drained less than clothes so faces stay warm.
  Face paint moved to fit the shorter forehead.
- **Fair and light skin** were a little too blue: the tint is now a ratio in linear light. That was a small part of the chalky look (0.015 of blue at most), so both tones are also a little deeper and warmer, and draining the colour keeps the warmth.

- **Most men of the bands have a beard or a moustache** (Block), about 80 in 100 where it was 71; one helper, `BandLooks`, picks every band person's look instead of three copies of the same lines.

Nothing changes in the save, in what co-op sends or in the character creator's choices.

Checks changed on purpose: skin now shines less than leather (Block's brief), so the shine check's order is bone, leather, skin, fur; the eye check in `tests/smoke_people_paint.gd` reads both faces of `player_face.png`, and the sheet's list of parts has the woman's head.
