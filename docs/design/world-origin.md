# World origin: the drawn world kept centred on the camera (current design)

Asked for by Block (2026-12-26, a world that feels endless; `docs/roadmap/far-world.md`).
First draft on branch `claude/project-thread-oz3lm8` (pull request 910).

Godot's official builds keep positions in single precision.
Its documentation calls that fine on foot only within about 8 km of the origin: further out, what is drawn close to the camera shakes.
So what each screen draws is kept centred on its own camera (`WorldOrigin`, `scripts/world/world_origin.gd`, static).

- **How:** every world node is a child of `main` (a `Node3D`), and the game uses no Godot physics.
  Once a frame `main._process` calls `WorldOrigin.follow(self, player.camera)`: when the camera is more than `SHIFT_M` (1024 m) from the origin in x or z, the origin moves to the camera's place rounded to `STEP` (512 m), and `main.position` becomes minus the origin.
  Heights are never shifted, so height fog and everything read by height stay as they are.
  The origin is in `Engine` metadata (`WorldOrigin.at()`), and `WorldOrigin.reset` puts it back to zero for a new world, the start screen and tests.
- **What does not change:** game state, saves, co-op messages and every node's own `position` stay in world coordinates.
  The origin is a drawing setting of one screen: the host and each client keep their own, nothing about it is sent, and a copy with no camera never shifts (Block's worry, 2026-12-26: "moving origin is bad for co-op and would make servers pointless").
- **Reading a place from a node:** a node's `global_position` is now the drawn position, not the place in the world.
  Code that needs the place uses `WorldOrigin.world_of(node)`; code that sets a node's place through its global position uses `WorldOrigin.place(node, pos)`; `WorldOrigin.drawn(p)` turns a world position into the drawn one (for a particle emitter's own box, a debug line).
  A node's `position` under `main`, or under a parent whose own position is a world position, is unchanged and needs none of this.
- **Shaders:** a shader that reads where something is in the world (`MODEL_MATRIX[3]`, a world-space vertex or `NODE_POSITION_WORLD`) includes `scripts/world/world_origin.gdshaderinc` and adds the `world_origin` shader global (declared in `project.godot`, set by `WorldOrigin.set_origin`).
  The origin is always a whole multiple of 512 m, so a texture that repeats every metre reads the same from the shifted position, and adding the origin back gives the same float as before the shift.
  The shaders that do: `blocks`, `water`, `grass_sway` (include), `pack_tree`, `tree_impostor` and `entity_textured`.
- **Precision left:** the positions the game keeps step 4 mm at the border, 65,536 blocks out (Godot's "maximum recommended single-precision range for any 3D game"), which walking does not show; that is why the border is there (Block, question 91001).
- **Tests:** `tests/smoke_world_origin.gd` (a found step): the origin's steps, `world_of` and `place` round trips, the shader global, and that no game state moves when the origin does.
  It also scans the code: a script under `scripts/` that uses `global_position` beyond the few lines listed in the test's `RAW_OK` (each compares two drawn places, or sets a 2D control) fails it, as does a shader line that puts a model's drawn position through a hash without `world_origin`, or sets `CAMERA_POSITION_WORLD` beside a `world_pos` without it.
  A new raw use that really compares drawn places is added to `RAW_OK` with the reason; anything else goes through `WorldOrigin.world_of` or `place`.
  `tests/walk_test.gd -- --from=X,Z` starts the walk at that place instead of the map's start (`--from=300,-50000` is 50,000 blocks north) and also checks that the camera is drawn within `SHIFT_M` of the centre the whole way while the player's own position stays its place in the world.
