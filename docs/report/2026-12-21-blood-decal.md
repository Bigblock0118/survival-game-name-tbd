# Blood decal (question 219): drops are drawn now, blocky, shared

Thread "Review blood decal preview"; asked for by Block (the decal's open preview), built on `claude/project-thread-s2l6dj`.

- **A real bug:** the blood drop quad on main (PR 190) had its triangles wound the wrong way, so Godot culled their top faces and no blood drop was drawn at all in the game.
  The in-game shot on main shows bare grass; the quad is wound clockwise from above now.
- **Blocky look (Block's rule that every texture is blocky):** a new 64 px atlas, `assets/textures/fx/blood_drops_blocky_2x2.png` (four 32 px patterns, hard edges, three tones), drawn by `python tools/fx/blood_art.py --blocky`, shown with nearest filtering.
  Block chose it over the soft atlas (question 1350, 2026-12-21), so the soft one is deleted.
- **Cheap:** `BloodViews` shares four quad meshes and eight age materials among all drops (a drop used to build its own mesh and material), and moves drops on to the next age step once a game hour (`EntityViews` calls `BloodViews.refresh`), so an old drop darkens while you watch instead of only when it is first drawn.
- **Co-op:** unchanged; a client draws the trail from the replicated blood entities and the clock.
- Smoke checks in `tests/smoke_animal_ai2.gd`: the atlases, the quad's winding, one shared material per age step, age steps, size by wound.
