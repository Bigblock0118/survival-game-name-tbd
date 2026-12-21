# Fallen log batching (2026-12-21)

Asked for by Block (2026-12-21: "do all 3 [performance options] as separate threads"), question 1551 of the draw call pass.
Branch `claude/project-thread-4hazjn`.

## Why

The draw call census (`docs/report/2026-12-21-draw-calls.md`) found about 2,900 generated fallen logs loaded at High, each a Node3D with its own CylinderMesh (its radii differ, so nothing was shared), a mesh of the lines it splits along and a mesh of its broken-off limbs: about 340 draws in view, with no visibility range.

## What changed

- `LogBatches` (`scripts/entities/log_batches.gd`) draws the logs of each 256 m block of ground as one MultiMesh of a unit cylinder, and joins their split lines and limbs into one mesh baked to world space (two surfaces: the lines have no normals, the limbs do).
- Each instance's transform is the log's turn and place; its custom data holds the radius, length, bark layer and end grain layer, and its colour the flat bark colour for a species with no end grain art.
- `log_textured.gdshader` gets `batched`: with it set the vertex stage sizes the unit cylinder (position, mid-height radius, end grain UVs follow) and corrects the normals itself, because the engine only corrects a node's own scale and not each instance's.
- The MultiMesh's `custom_aabb` covers the sized logs; the engine's own bounds know only the unit mesh.
- `EntityViews` sends a log added or changed without animation (and of a species with bark art) to its block; a block joins again at most once a frame inside `LOG_BUDGET_US` of the shared frame budget (`FrameBudget`).
- A log being felled (added with animation) and a species without bark art stay nodes; so do stumps (question 1670).
- No log is rounded to a size, and no far log loses its lines or limbs.

## Numbers

EntityViews alone, 7,400 logs in a 600 m field, Forward+ on lavapipe, 960 x 400, six camera spots (low, 30 m up, one 2.4 m from a log):

- main: 8,045 to 9,688 draws.
- this branch: 36 to 53 draws.

## Same picture

Pixels that differ from main, of 384,000 each: 145, 395, 268, 179, 236 and 488; those that differ by more than 3 levels: 39 to 107, all single pixels on the silhouettes of logs far from the camera (positions are sized in the shader instead of in the mesh, so they round differently in the last bit).
The near log, its limbs, its split lines and its shading are the same.
It is not 0, unlike the tile batching, which only moved whole parts.

## Tests

`smoke_felling_look` is changed on purpose: a log added without animation is no longer a node, so it checks the batch (one MultiMesh and marks mesh per block, each instance's radius and length, the unit cylinder's mid-height radius, the bounds, joining again on removal) beside the node checks for a log going over.
