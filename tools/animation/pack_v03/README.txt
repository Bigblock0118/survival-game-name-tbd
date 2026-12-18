SURVIVAL GAME — MOTION PACK V03
AXE SWING FIX | Godot 4 GLB assets only

REPLACE THE V02 ANIMATION LIBRARIES WITH:
animations/survival_third_person_motions_v03.glb
animations/survival_first_person_motions_v03.glb

Updated standalone examples:
examples/axe_chop_third_person_example.glb
examples/axe_chop_first_person_example.glb

The remaining five clips (digging_stick, knapping, fire_drill, spear_throw,
eat) retain the exact V02 animation data; their example GLBs are unchanged.
Same 28 bone names and hierarchy. The updated clip is still named axe_chop,
duration 1.60 seconds, chop_impact event at 0.86 seconds. No game code.

AXE CHANGE
- No reference-axis switch as the shaft passes horizontal.
- Smooth continuous swing-plane orientation with no axial spin.
- Left and right palms use fixed tool-relative rotations; wrists and elbows
  follow the shaft. The visible axe in the example GLBs is skinned to RightGrip,
  a child of RightHand. This means the axe cannot independently roll or spin
  inside the rendered hand even between animation keys.
- The original axe's geometric pivot lies 35 mm below the right grip center
  along the shaft. The example includes this offset.
- First-person viewmodel uses the same locked grip as the third-person one,
  with camera-relative arm and framing adjustments.
- The axe clip is baked at 120 Hz for smooth interpolation; the remaining
  five library clips retain their original 30 Hz data.

HANDOFF FOR CLAUDE
1. Import the two V03 animation libraries as Godot scenes with animation enabled.
   Keep the axe clip name and playback duration as they were.
2. For the axe only, prefer parenting the held visual mesh to the RightGrip
   anchor. Maintain a fixed local rotation/pivot offset, as in the example
   GLBs. Do not animate the axe's rotation independently during the swing.
   The 35 mm offset is along the model's shaft toward its butt, not a fixed
   global axis. Verify the correct local axis with the example.
3. Tool_Main remains available at the original shaft pivot and follows the
   same continuous orientation, for compatibility. It may show very small
   differences relative to the palm between baked keys; RightGrip is the
   recommended rigid attachment.
4. Import/retarget if needed to the existing game skeleton. Preserve the
   grip's local rotation and the example's tool alignment when rebaking.
   Use a high animation import sampling rate (120 FPS if your Godot import
   settings expose it) for the axe clip; do not deliberately reduce it before
   checking the swing.
5. The example scenes already contain their tool models. Do not spawn a second
   copy of the axe mesh on top of them. No gameplay logic is included.

VALIDATION
Four updated GLB files were reimported in Blender and sampled at 240 Hz,
including half-frames between baked keys. The relative rotation of the grip
anchor to its hand was zero within floating-point precision. The separate
Tool_Main track has small interpolation deviations, as measured in
axe_grip_validation.json. In the updated examples the axe skin instead follows
RightGrip so that its local orientation is rigid. Godot import/playback
verification is recorded in import_validation.txt.

The live game rig is not present here, so verify retargeting and the game's
attachment transform after integration. This is an art-only asset correction.
