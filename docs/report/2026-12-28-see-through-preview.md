# See-through piece preview

Asked for by Block (2026-12-28, from a list of quickest wins): the place preview should show the real piece, not a wireframe cube.
He saw the first picture and asked for it "more translucent"; it is now about 14% alpha.

## What changed

- `PlaceGhost.plan` also returns `solids`, the piece's own boxes (shapes, roof pieces, level beams), and `PlaceGhost.fill` draws them as faces into a second `ImmediateMesh` (`Player._fill_node`), tinted green or red.
- The outline box and the reason line under the crosshair are unchanged.
- The gap count (shelter panel, red outlines) and taking a piece down for a full refund already existed, so only a tip mentions them.

## Tests

- `tests/smoke_place_ghost.gd`: a shape and a roof piece carry `solids` inside their outline box, and the fill is 12 triangles a box.
- Pictures taken with the software renderer: `previews/see-through-preview/see_through_preview_v2.png`.
