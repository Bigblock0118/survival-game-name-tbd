# Cut log's bark changes look every hit (2026-12-20)

Reported by Kyle (2026-12-20): cutting raw timber from a log lying on the ground, the bark texture changed with every hit.
Branch `claude/project-thread-05zc7a`.

## Cause

- PR 300 made every log and stump share one bark material per species, with each one's radii as `instance uniform`s in `log_textured.gdshader`.
- Godot keeps instance uniforms in one global buffer (`rendering/limits/global_shader_variables/buffer_size`, 65,536 values), and every instance that uses them takes 16 slots, so only about 4,096 nodes can have them.
  A fresh world already has about 1,500 logs and stumps, and Kyle's explored world has tens of thousands of entity nodes.
- Past the limit a node gets no slot, and its shader reads whatever another node left in the buffer, so the bark's scale round the log comes out wrong.
- Each hit on a log rebuilds its node (`EntityViews._on_changed`), which frees its slot and asks for a new one, so the bark drew at a different scale after each hit.

## What changed

- `log_textured.gdshader` has no instance uniforms.
  It reads each log's size from its own `CylinderMesh`: the end grain from the caps' UVs (Godot maps each cap's disc into a fixed square of the UV map), and the bark's wrap from the side normals, whose slope is (bottom − top radius) / height, so every side vertex gives the same radius at mid-height.
- `EntityViews._wood_material(species, flat)` no longer sets anything on the node.
- A render on lavapipe of two cylinders (a tapered log and a flared stump), old shader with correct instance uniforms versus the new one, gave the same image pixel for pixel.

## How it was tested

- `tests/smoke_felling_look.gd`: each log keeps its own radius in its own mesh, the log shader has no instance uniforms, and every side vertex of a log gives the shader the cylinder's mid-height radius.
- Full smoke test.

## Left open

- `CLAUDE.md`'s "Share materials" rule suggests `instance uniform`s for what differs per thing; that only holds for fewer than about 4,096 nodes at once.
  Suggested wording for Block or Kyle to approve: use instance uniforms only for things that stay well under a few thousand nodes, and otherwise put the difference in the mesh or MultiMesh instance data.
- Tall grass (`TallGrassView`) also uses an instance uniform (`appear`); it is not known whether it gets near the limit.
