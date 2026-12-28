# Aim shapes

What a thing is aimed at, hit and outlined by follows what is drawn (`AimShapes`, `scripts/entities/aim_shapes.gd`; asked for by Kyle, 2026-12-28: "everything needs better hit boxes"; first draft on branch `claude/project-thread-1bwsv2`, pull request 1114).
Before, everything but fallen logs and loose items had an upright box that never turned: a tree's was as wide as its foot up to the sky, a wolf's as wide as it is long, a red deer's stopped 0.9 m under its antlers, and a log trough's lay across the trough.

- **Trees and stumps:** rounds stacked up the drawn trunk, one each quarter of a model metre (`TreeBark.profile`, the girth step, the turn and the lean), so they thin with it.
  A trunk only thins upward, so limbs and leaves near its axis don't widen it.
  A tree built by `TreeModels` uses that trunk's own flare and taper.
- **Bumping into a trunk** uses three crossed boxes (as round as eight sides) as thick as the drawn trunk at chest height, the same all the way up: a box that thinned upward would leave ledges to climb.
- **Animals and carcasses:** every part of the model (`AnimalModels.build`) in its rest pose, turned with the animal, so legs, neck, head, antlers and tail are all hit and the air beside them isn't.
  It is read from the model itself, so a new or changed animal needs nothing here; an animal thinner than 0.16 m counts as that thick.
  `Thrust.find` and `Hunting._fly` use the same shape on the host, with the aim slack they had (a kept animal still gets none).
- **Things set down** (vessels, baskets, sledges, lights, traps, beehives): one box measured from the model, turned as it is drawn.
  The boxes are in `data/aim_boxes.json`, written by `tools/aim/write_aim_boxes.gd`; run it after adding or changing such a model, or a plant's.
  `smoke_aim_shapes` fails while the table is out of date.
  Canoes, racks, sluices and a dead player's remains turn too; other placed systems keep their own box (the registry's `aabb` hook).
- **Plants:** as wide and tall as the stage they are in now (the same table), from 0.3 m wide and 0.2 m tall up to 1 m wide and 2.2 m tall, still soft (`aim-outlines.md`).
  Seaweed that the tide has left is lower and wider, as it lies (`Sea.plant_reach`).
- **A band's people** are aimed at where they are on their walk, not anywhere along it.

`EntityManager.aabb_of` stays the upright box round a thing, for the buckets, the host's reach check and set-downs.
The look line among 400 trees, plants and animals takes the same time as before (about 0.9 ms in a cloud container): a thing is first turned away by its distance from the line.
