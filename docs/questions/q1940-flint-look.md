# Questions 1940 to 1941

Raised while fixing the flint look (Block, 2026-12-22: "flint textures need to be fixed"; Block chose black glass with its facets kept, which matches Kyle's PR 436 asking for black flint; Block approved the built look: "that art is good").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1940. **Should chert's broken face show ripple rings too?** Flint's nodule now shows the shell-like ripple rings of a conchoidal break on its broken end (`RIPPLED` in the art generator's `knap_stones_voxel.py`).
      Chert breaks the same way, a little less cleanly.
      Options: (a) **flint only for now** (recommended: it marks flint as the finest stone, and chert's look was approved as it is); (b) chert too, with fainter rings; (c) every knappable stone that breaks conchoidally (chert, flint, obsidian, quartzite).
      **Answered by Block (2026-12-22, on a card): (c), every knappable stone that breaks conchoidally (chert, flint, obsidian, quartzite) shows the ripple rings.** Block approved the preview, and its merge (2026-12-24).
      First draft on main (pull request 690).

1941. **Should pale stones on the ground lose their blue cast?** In the game's midday light the cream rind of a chert or flint nodule, and pale stones like quartz, look pale blue-grey on the ground, because the sky's blue fill light is strong on bright, unsaturated colours.
      Options: (a) **leave it** (recommended for now: it is how the light falls, and the dirt and darker stones read right); (b) warm the pale rinds a little (more buff than cream) so they stay warm in sky light; (c) look at the ground items' shading and the sky fill together in a lighting pass.
      **Answered by Block (2026-12-22, on a card): (c), look at the ground items' shading and the sky fill light together in a lighting pass.** Not done yet.
