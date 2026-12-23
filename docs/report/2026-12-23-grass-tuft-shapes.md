# Every grass tuft its own shape (2026-12-23)

Asked for by Kyle: "the grass on top of the grass blocks need more models, they look all the same".

- Cause: each 16 m chunk column drew each of the four clump shapes as one tuft mesh, so the tufts of a shape nearby were the same blades turned and sized.
- Built: the grass shader bends every tuft its own way (curl, squash, bow, splay) and gives it its own warmer or cooler green with some paler tips, by a hash of where it stands.
  Numbers in `data/plants.json` tall_grass `tufts` `vary` (`TallGrassView.vary`).
- Cost: vertex shader work only; no new meshes, draw calls or triangles.
- Kyle picked look B from previews (project files, `grass-tufts/`).
- Tests: new step `smoke_grass_vary`; `smoke_grass_tone` now checks the shader line with the tint in it.
- Not yet tried on a real graphics card.
