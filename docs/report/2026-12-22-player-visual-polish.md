# Player model texture and animation polish (2026-12-22)

Requested by Block; first draft on `codex/player-visual-polish`.
The existing box body, male/female dimensions, all garment models, joint names and Block's six authored clips are retained.
No gameplay, authority, input, networking, save or world generation changes.

## Animation

- Walk/run: restrained lateral weight transfer, hip/torso counter-rotation, head stabilization and arm flex over the existing speed-driven stride.
- Stance changes: 0.24 s eased transition from the displayed pose to stand, move, sneak, sit, crouch, swim or climb, also easing the swim root lift.
- Large position corrections reset the stride rather than starting an apparent sprint.
- Actions preserve the underlying stance at their endpoints and fade its contribution out toward mid-clip.
- Q473: the two abrupt source lower-arm turns in the third-person eat motion are smoothed in `bake_motion_pack.gd`; compensate the held pivot so the tool's authored turn is preserved.
  The bake leaves the other five clips and the first-person eat keys unchanged.
- The additional authored clips and the FOV setting remain as agreed in questions 470–472.

## Player materials

Block chose to retain the chunky voxel style and improve natural skin, hair, fibre, leather and fur.
New procedural material candidates are 64×64, deterministic, periodically sampled and use the existing six texture keys and pixel shader.
A raw before/after texture preview was shown to Block; the generator writes candidates outside the runtime asset tree, so the approved existing textures remain active until Block reviews the proposed ones.
An in-game lighting preview requires a Vulkan-capable machine (not available in the executor).

## Verification

Local Godot 4.8 import and motion-pack bake succeeded.
The focused player motion, motion-pack and player look checks passed (80 checks, 0 failed) in a standalone SceneTree harness.
New coverage includes swim transition and exit, network position correction, action endpoints and the eat forearm's worst sampled turn.
The full smoke suite was started locally; its result and CI remain required before merge; no gameplay screenshot or live co-op playtest claimed.
