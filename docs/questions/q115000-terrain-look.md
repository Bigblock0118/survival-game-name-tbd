# Questions 115001 to 115005

Numbers in the terrain look Block asked for on 2026-12-28 (pull request 1150, `docs/design/block-looks.md`).
Block gave the ranges for the land tone (7 to 9 percent), the roughness (0.96 to 0.72), the ambient occlusion's reach (about 0.6 m), the sky's share (0.6 to 0.8) and the damp band (about 0.35 m); these are the ones left open.

115001. **How dark the corners get:** a block's corner is 0.80, 0.60 or 0.42 of its brightness with one, two or three cells crowding it (`ChunkMesher.CORNER_SHADE`).
     The first version had 0.87, 0.74 and 0.60.
     **Answered by Block (2026-12-28, on a card with before and after pictures):** "Stronger corners and rings"; the exact numbers are the session's.
     **As built until a playtest (Block's rule, 2026-12-24).**
115002. **How deep the relief looks:** 0.03 m from the deepest crack to the surface (`relief_m` in `blocks.gdshader`).
     Options: (a) **as built**; (b) half; (c) deeper.
     Recommended: (a), since low sun picks out pebbles and seams without the ground looking like plastic.
     **As built until a playtest (Block's rule, 2026-12-24).**
115003. **How much of the ground puddles take:** in steady rain about the lowest third of a rough surface stands under water, more in some spots, and none until the ground is 15 percent wet.
     Options: (a) **as built**; (b) fewer; (c) more.
     Recommended: (a), so rain shows but the ground keeps its look.
     **As built until a playtest (Block's rule, 2026-12-24).**
115004. **How dark a damp bank is:** up to 62 percent less light back than dry ground, as wet soil is.
     Options: (a) **as built**; (b) lighter.
     Recommended: (a), since less didn't show beside bright water.
     **As built until a playtest (Block's rule, 2026-12-24).**
115005. **How dark the ground is at a trunk's foot:** 58 percent darker to the eye where the roots end, gone 0.95 m from there (`ContactShade`).
     The first version had 42 percent in linear light, about a quarter to the eye, and 0.45 m from the trunk, mostly under the roots.
     **Answered by Block (2026-12-28, on the same card as 115001):** "Stronger corners and rings"; the exact numbers are the session's.
     **As built until a playtest (Block's rule, 2026-12-24).**
