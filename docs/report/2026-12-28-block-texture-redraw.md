# Block faces redrawn from shapes (asked for by Block, 2026-12-28)

Block reviewed the block PNGs and asked for crisper stylized realism under three rules, now in `docs/texture_style.md`.

- Redrawn: dirt, subsoil, gravel, granite, limestone top (now two looks) and side, all 21 dry stone walls, plank block and plank block top.
  The grass, forest floor, heath, trail earth and packed earth sides keep their fringe and take the new dirt.
  The wood-tinted plank pictures and the cave formation picture are remade from the new faces.
- Each picture now carries height in its alpha channel for the terrain lighting work (pull request 1150).
  Nothing on `main` reads alpha yet, so the order the two merge in doesn't matter.
- Faces the game may turn per block keep their outer 2 pixels plain.
- Material Maker: the 1.8 Linux download opens its window but crashes on `--export-material`.
  Opening its source with Godot 4.8 and running `tools/materials/export.gd` exports fine.
  Its limestone and dirt are sharper, but their cracks and clods cross the tile edge, so they can't be turned per block without more work.
- Still to do after Block's look: the remaining block faces (grass, sand, chert, basalt, sandstone, clay, loose and rubble forms, wood and bark).
