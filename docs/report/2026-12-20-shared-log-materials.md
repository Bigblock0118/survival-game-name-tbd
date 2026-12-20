# Trees and water stop being drawn on long runs: logs share materials (2026-12-20)

Reported by Kyle (2026-12-20), in a single-player world on his PC (Windows, D3D12, AMD RX 5600 XT, 300 m view):
trees vanished as he ran past them, a spruce he could target wasn't drawn, a tree lay on its side that nobody cut, and a river bed showed no water.
Branch `claude/project-thread-j9xl8l`.

## Cause

- His `godot.log` was hundreds of MB of "Cannot create uniform set because there's not enough room in the RESOURCES descriptor heap".
  Once the D3D12 descriptor heap is full, anything new the renderer sets up (a tile's tree MultiMesh, a water mesh) can't bind its data, so it is not drawn or is drawn with the wrong data.
- The biggest user: every fallen log and stump built its own `ShaderMaterial` (its radii were material uniforms), and each of its two marks meshes (`WorldClues.marks_material()`) its own `StandardMaterial3D`.
  Generated deadwood logs come with every region, and their nodes stay for the whole explored world.
  A fresh world here already had 4,520 materials, 4,450 of them for its 1,484 logs; Kyle's world had 347,000 entities and 43,557 nodes (his F10 report), so several times that.
- Headless runs here (single player and a joined co-op client, running a few kilometres) found every tree drawn by the game's logic, so nothing in the entity or tile code drops trees.

## What changed

- `EntityViews._wood_material` keeps one bark material per species and colour; each log's or stump's top and bottom radius are `instance uniform`s in `log_textured.gdshader`, set on its node.
- `EntityViews.marks_material()` is the one shared material for marks, chips and stubs (and a second one, without shadows, for the cuts on a standing trunk).
- A fresh world now has 75 materials instead of 4,520.
- `CLAUDE.md` and `CONVENTIONS.md`: a rule to share materials between things the world has many of.
- The "Fix co-op kicks" thread raises the D3D12 heap size itself (`max_resource_descriptors`, PR 299); this change keeps the game well inside it.

## How it was tested

- `tests/smoke_felling_look.gd`: two logs share one bark material and one marks material, and each keeps its own radius.
- Full smoke test.

## Left open

- Entity nodes (logs, stumps) are kept for every region ever made, not only near players; with shared materials they cost little on the card, but they still add nodes on a very long run.
