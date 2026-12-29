# Hit boxes follow what is drawn (2026-12-28)

Asked for by Kyle (2026-12-28): "everything needs better hit boxes", with pictures of the outline standing round a trunk like a wide box.

- Every animal, tree, plant stage and set-down thing's box was measured against its model.
  The worst were trees (one width from foot to top), animals (a square as wide as they are long, which stopped under a deer's head), nets, troughs, sluices, torches, baskets and beehives.
- The aim, the outline, blows, throws and shots now use the drawn shape (`AimShapes`, `docs/design/aim-shapes.md`), and you bump into a trunk as thick as it is drawn.
- One smoke check changed on purpose: "a thrust 0.2 m beside the deer still catches it" now measures from the deer's nose, not from the corner of the old square.
- New step `smoke_aim_shapes`; no save or co-op format change.
- Not yet tried in the real game on a graphics card.
