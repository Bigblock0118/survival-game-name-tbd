# Ground chunks drawn in groups (2026-12-21)

Question 1550 (merge the middle ring of chunk meshes), build now: chosen by Block, 2026-12-21, after the draw call pass (PR 371) left the ground's chunks as the largest group of draws.
Branch `claude/project-thread-wa87b7`, from main `2932a820`.

- `GroundGroups` (`scripts/world/ground_groups.gd`) puts the chunks of a 4 x 4 block of chunk columns (64 m, every height) in a group.
  A group whose every chunk is well inside the view distance (40 m, `JOIN_IN`) and that is more than 48 m from the camera (`NEAR_M`) has its chunks' opaque surfaces joined into one mesh on a worker thread; the main thread only uploads it (at most two a frame).
  Joined chunks keep their own node for their water only, with the whole chunk's bounds, so water is cut off and sorted as before.
- Before a chunk of a joined group reaches the view's edge (16 m, `SPLIT_IN`) or the camera comes near, the group is split back into chunk meshes, made a few a frame from the kept arrays and swapped in at once, so the edge of the view still cuts off chunk by chunk and near ground shows edits as soon as they are meshed.
- An edit in a joined chunk meshes that chunk as before and joins its group again on the workers.
- Arrays are kept only for groups that are joined or about to join; a far chunk's are let go and the chunk is meshed again on the workers when its group comes to join.
- `ChunkRenderer.join_ground = false` draws every chunk on its own, for comparisons.

## Measured (lavapipe, High, settled world, four directions from the start)

| | before (main `2932a820`) | after |
|---|---|---|
| All draws per view | 2,146 / 1,923 / 1,788 / 1,885 | 1,740 / 1,462 / 1,230 / 1,450 |
| Ground's draws per view | 839 / 886 / 961 / 1,030 | 418 / 426 / 464 / 595 |
| Video memory | 984 MB | 986 MB |
| Memory (static) | 1,367 MB | 1,494 MB |

- About 190,000 more triangles go to the graphics card in each view, because a group is culled as one box against the camera's view instead of chunk by chunk; the vertex work this adds is small next to the draws saved (the Optimum tier's card draws 20 M triangles a frame at High).
- The extra 127 MB of memory is the kept arrays of the joined groups (978 chunks at High); a first version that kept every chunk's arrays used 298 MB more.
  Letting a joined group's arrays go too, and meshing its chunks again when it splits, would take that back at the cost of more mesher work on each split; not done.
- Pixels: shots of the ground alone, joined against single in the same paused view (960 x 400, four directions), differed in 4, 151, 0 and 1 pixels; two shots of the single chunks differed in 131 pixels in the second view by themselves (the water's animation), so the picture is the same.

## Walk test (headless, cloud 4 cores, sprinting into new land on High)

- Without groups (`join_ground = false`): average 25.5 ms, 4 frames over 100 ms.
- First version: average 29.4 ms, 10 frames over 100 ms (the check allows 6): every chunk that streamed into a joined group joined the whole group again (888 joins in the walk).
- Now a group joins only once its chunks have stopped changing for 0.3 s: 353 joins, the groups' own part 0.65 ms a frame on average (10.6 ms at worst), average 25.8 ms, 4 frames over 100 ms.

## Tests

- `tests/smoke_ground_groups.gd` (`smoke_ground_groups`): the join keeps offsets and indices, groups join at a long view distance, a group draws its members' triangles, joined chunks keep only water, near groups stay single, an edit in a joined chunk joins it again with the new ground, a split happens a few meshes at a time, a short view splits every group, and arrays let go are meshed again and joined.
