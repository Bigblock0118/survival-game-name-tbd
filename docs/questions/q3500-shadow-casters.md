# Questions 3500 to 3509: what casts the shadows

Raised by the low-sun and snow measure of 2026-12-23 (thread "Measure low-sun shadow and snow cost"; `docs/report/2026-12-23-low-sun-snow-measure.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3500. **Draw each close-up pack tree on its own instead of one MultiMesh per model?**
      In thick forest the pack trees within 31 m of the camera are 65 to 80 % of the shadow pass, and each model's MultiMesh is drawn whole into each shadow split and by the camera, trees behind the camera too.
      One MeshInstance3D per tree, sharing the model's mesh, is still drawn as one instanced draw, but each tree is culled on its own: on lavapipe the shadow pass fell 16 to 32 % and the camera's triangles 21 %, with the same draw calls and the same picture.
      Options:
      (a) Build it, with a pixel-by-pixel check that the picture is unchanged, and the same for close-up plants, stones and sticks if it helps them too (recommended: it keeps the look and cuts the biggest caster).
      (b) Build it for trees only.
      (c) Leave it: the frame rate on Block's PC is held by the processor, not the graphics card.
      **Answered by Block (2026-12-23, on a card): (a), build it for trees and small things.**
      Built in pull request 613 (`ModelNodes`): a pack tree is one node each; plants, stones and sticks keep a MultiMesh for their fade bands, one per 16 m square, which on lavapipe saved about as much as one node each for 23 more draws a pass.
3501. **Merge flat faces of one colour in the voxel stone and plant models?**
      A chert or flint stone on the ground is about 9,500 triangles and a hazel coppice 14,000; faces of the same colour lying flat side by side could be drawn as one, with the same picture.
      Options:
      (a) Look at how `VoxelItems` builds its meshes and report what merging would save, before any change (recommended).
      (b) Leave it.


**Answered by Block (2026-12-24, on a card): (a), look at how VoxelItems builds its meshes and report the saving, before any change.** No change yet.