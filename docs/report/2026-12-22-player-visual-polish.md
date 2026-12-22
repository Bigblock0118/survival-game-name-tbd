# Player model texture and animation polish (2026-12-22)

Requested by Block; first draft on branch `claude/player-visual-polish-1797979659`, pull request 511, carried on from Codex's PR 500.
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
New procedural material tiles are 64×64, deterministic, periodically sampled and use the existing six texture keys and pixel shader.
Block approved the six raw tiles on 2026-12-22; the exact reviewed PNGs replace the runtime assets, with no model, UV, shader or import changes.
The [before/after preview](../previews/player/player-textures-before-after.png) is retained for review.
The generator still writes to a separate review directory by default.
An in-game lighting preview requires a Vulkan-capable machine (not available in the executor).

## Verification

Local Godot 4.8 import and motion-pack bake succeeded.
The focused player motion, motion-pack and player look checks passed (80 checks, 0 failed) in a standalone SceneTree harness, including after importing the approved textures.
The earlier world-based targeted run passed with 201 checks, 0 failed; a repeat including the texture-array checks was started after integration.
New coverage includes swim transition and exit, network position correction, action endpoints and the eat forearm's worst sampled turn.
The full smoke suite was started locally; its result and CI remain required before merge; no gameplay screenshot or live co-op playtest claimed.
