# Held axe faces forward (2026-12-22)

Asked for by Kyle: in first person the hafted stone axe was held with its head sticking out to the left, and only faced forward while it was being swung.

- The axe and mallet models hold their head out to the side; Block's baked chop turns the tool about 90 degrees forward at its start and back at its end, so between swings the head pointed sideways.
- `ActionMotions.turn_head` turns the first-person held model so the head faces forward at rest (`data/motions.json` "fp_head_turn": hafted stone axe, hafted ground axe, copper axe, wooden mallet).
- `ActionMotions.unturn` takes the chop's own turn back out of its baked keys ("fp_turn"), so mid-swing the axe sits exactly where the pack swings it and the motion still starts and ends at rest.
  The copper axe, whose blade is on the other side, now faces its blade forward in the swing too, where before it swung blade-back.
- Third person (other players, racks, fires) is unchanged.
- New smoke checks in `smoke_motion_pack`: each turned tool's head faces forward at rest, the mid-chop pose matches the pack, and after a chop the axe is back facing forward.
