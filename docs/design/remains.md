# Remains where you fell

Built for question 95501 (Block, 2026-12-27, on a card: "a body lying where you fell, with your gear heaped beside it as one pile"), idea 1 of `docs/roadmap/mod-inspired-features.md`, after the Vintage Story mod Player Corpse.
First draft on main (pull request 956).

## What the player sees

- When you die, your body lies where you fell, on its back, drawn from your own look (skin, hair, body, height and build) wearing what you wore.
  The body shows that character's own clothes as worn when they fell (each slot's garment, its material and dye), never a generic set (Block, 2026-12-27, when he looked at the preview).
- Everything you carried (hotbar, back, off hand, the belt's tools) lies heaped at its right side as one pile: a low bundle with the first few things on top.
  Worn clothes still stay on you, and the map slot's map still comes with you and marks where you fell (`Maps.mark_auto`), as before.
- The target box says "Your remains" (or "Remains of" a name in co-op), how many things lie there and the first few of them.
- E takes the next stack that fits, whole or as much as fits; hold E takes everything that fits (the registry's `take_up`).
  When the last of it is taken the body goes with it.
- Dying with nothing carried leaves no remains.
- After `remains_fade_days` game days (`data/survival.json` "respawn", 30, a tuning number) the body is gone and what is still in the heap is left lying as loose stacks round the spot, as dying left things before, so remains never pile up in a world.

## How it works

- `PlayerSurvival.die` gathers the stacks it used to drop in a ring and hands them to `Remains.leave`, which adds one entity `{"type": "remains", "pos", "yaw", "by", "name", "body", "look", "worn", "gear", "left_h"}` at ground height (never on a lit fire, `FireClear.off_fire`).
- The heap is the remains entity's own `gear` list, not ground piles: a `GroundSpots` pile holds one kind of thing, so a pile of everything a player carried can't be one, and the plan's "picking up one or all" is kept by E and hold E on the remains instead.
- A registered system (`Systems`, `docs/design/system-registry.md`): `aabb`, `interact`, `take_up`, `step`, `hint` (`RemainsHints`), `mesh` (`RemainsMeshes`), `redraw`.
- `step` runs in the curing pass like a ground item's: each stack cures as on the ground (`Curing.GROUND`) and food spoils as it would lying there (`Spoilage.step_item` at the remains' place), and it lets the gear go loose once the remains are old enough.
  Raiders don't take food from the heap (`Raiders.step_ground` only reads loose item entities).
- Drawn as `PlayerModel.build` turned to lie face up with its feet at the entity's place, and a bundle box with up to six voxel item models on it (`RemainsMeshes`); one shared bundle material is kept on the view.
- The save holds the entity like any other (`store_var`), so the save version didn't change.
- Co-op: a host-made entity; E and hold E go through `request_interact` and `request_take_up`, already forwarded, so no new call.
  Anyone may take from anyone's remains, as with anything on the ground (question 95502 (a), answered by Block, `docs/questions/q95500-mod-inspired-features.md`), and the owner is told who took what (`Ownership.tell_owner`).
- One life only: an out player's remains stay for the others to collect.
