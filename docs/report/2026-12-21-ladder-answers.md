# Rope ladder answers: any load, tiring climbs, a climbing pose (2026-12-21)

Block answered three rope ladder questions on cards (1741, 1744, 1745), built on branch `claude/project-thread-6oha0z`.

- **Any load climbs, only slower (1741).** The 25 kg limit is gone.
  `Climbing.speed_factor` slows a climb from full speed at 10 kg carried to a quarter at 100 kg and beyond (`climb_easy_kg`, `climb_heavy_kg`, `climb_slowest` in `data/survival.json`), far more than a load slows walking.
  A hitched hauler still has to be unhitched first.
- **Climbing tires you like sprinting (1744).** The client tells the authority when it takes hold and lets go (`request_climb`, forwarded for co-op clients like sneaking); moving on a ladder then counts as sprint activity for the meters, and hanging still as resting.
- **A climbing pose (1745).** Other players see the new `PlayerRig` "climb" stance: the body turned to the rungs, hands up on a rung, knees bent, each hand reaching with the other side's foot as they move.
  Preview: `/mnt/project-files/previews/rope-works/climb_pose_v1.png` (shot script `_shot_climb.gd` beside it).

Field guide: the rope works page says a load slows a climb and climbing tires you like running.
Tests: `smoke_rope_ladders` checks the slowdown, the sprint activity, the flag and its co-op forwarding, and the pose.
