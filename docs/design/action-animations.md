# Action animations (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Action animations (asked for by Block, first draft): `ActionMotions` (`scripts/player/action_motions.gd`) picks a motion for each action (`pick(item, kind, action)`: the result's action, then `by_item`, the tool's `form`, then the kind: swing, scoop, place, throw, shoot, eat, drink, map, gather) and samples its keyframes from `data/motions.json` (validated by `GameData`).
  First person, `ActionFeedback.play_motion` / `on_swing` pose the held tool's pivot each frame from the render clock (no tween); third person, `ActionMotions.pose(model, motion, t)` turns `PlayerModel` joints from their rest rotations (`hips_pos` moves the hips, `held` turns the tool in the hand) and `RemotePlayers.act` plays the motion of a co-op player's action over their stance (`PlayerRig`, `data/motions.json` "stances": walk and run cycle from their speed, idle breath, swim, sitting by a burning fire, crouching after working a workpiece; Block, question 176; climbing a rope ladder hand over hand, Block, question 1745).
  Every strike, crossing and coil is now made in the world (the crafting window is gone, Block, question 782): a strike plays the held tool's motion and a crossing or coil the hands' gather motion (`player._do_work_cell`; Block, question 177).
  Held actions stop when their job is done (Block's Stone Age playtest, findings 7, 18 and 23, 2026-12-24; vault task T-0137): a refusal that holding left click or E won't change (the fire is already burning or needs another step first, nothing to do with that item, no room for what you dig) comes back with `"stop": true` (`GameAuthority._fail_stop`), and `HeldStop` sends nothing more for that key, so the message shows once and the hands go back to rest (`ActionFeedback.on_swing` plays no motion for it).
  It works again when the key is let go and pressed again, or another item is taken in hand; a refusal that can change while held (too far away, still working) stays a plain `_fail` and repeats.
  On a co-op client the host's answer carries the stop (`Player.held_stopped`, from `main._on_net_result`).
  A new refusal of that kind uses `_fail_stop`; first draft on branch `claude/project-thread-22mami` (pull request 848).
  Player code emits `acted(method, res, target)` for placing, throwing, eating, drinking and map strokes, and `NetSession.ACTIONS` carries them (eat and drink included) to other players.
  A new action needs its kind there and a motion in the data.
  First person also draws your own hands (`FpHands`, Block, question 175): the right fist and forearm round the held item, the left hand up a two-handed tool's shaft, in skin or worn mitts' fur, under the tool's pivot so they follow every motion (numbers in `data/motions.json` "fp_hands").
  Visual only: nothing reads game state.
  Block's motion pack (v03, first draft): `tools/animation/bake_motion_pack.gd` bakes the GLB clips in `tools/animation/pack_v03/` onto these rigs into `data/motion_pack.json` (never edit it by hand: re-run `godot --headless --path . -s res://tools/animation/bake_motion_pack.gd`); its motions (chop, dig, knap, drill, throw, eat) replace motions.json's of the same name.
  Baked motions (`"baked": true`) hold quaternion keys from each joint's rest and slerp linearly (`ActionMotions.is_baked`); their first-person keys also carry `arm_r`/`arm_l` (where each forearm reaches) and `hand_l` (the left fist), read by `ActionMotions.fp_arms` and applied by `FpHands.aim` from `ActionFeedback._aim_arms`.
  The bake reads `RemotePlayers.HELD_POS`/`HELD_ROT`, `ActionFeedback.TOOL_ROOT`, `FpHands` and `HeldModels`' tilt: when those change, re-run the bake.
  Held axes face forward in first person (Kyle, 2026-12-22: the axe was held with its head off to the left until it was swung).
  The axe and mallet models hold their head out to the side (the copper axe's blade to the right, the others' to the left), and the baked chop turns the tool forward itself at its start and back at its end.
  `ActionMotions.turn_head` turns the first-person model about its shaft by `data/motions.json` "fp_head_turn" degrees, so the head faces forward at rest; racks, fires and other players keep the model as built.
  `ActionMotions.unturn` takes the pack's turn ("fp_turn", 90 degrees for chop) back out of the baked keys, fading it in with how far the pack has turned, so the chop still starts and ends at rest and mid-swing the axe sits exactly where the pack swings it.
  A new axe-like tool whose head isn't forward at rest gets an "fp_head_turn" entry.

- Player visual polish (Block, 2026-12-22; first draft on main, pull request 511, carried on from Codex's PR 500): `PlayerRig` uses a render-only 0.24 s smoothstep crossfade from the last displayed stance to the live target, including swim tilt and root lift; a large position correction resets its stride rather than playing a sprint.
  Walking and running add a small pelvis/torso counter-turn, head counter-turn, arm flex and lateral weight shift (`stances.gait` in `data/motions.json`).
  Action motions retain the base stance at their start and end without changing mid-clip authored keys, game timing or network state.
  The v03 eat clip's two abrupt third-person forearm turns are smoothed in the bake (question 473); the local held pivot is compensated to keep its authored world rotation.
  Action-to-action transitions blend from the last displayed pose for up to 0.12 s (at most one fifth of the new clip), on the render clock; the baked data, action duration and impact times stay unchanged.
  First-person arm endpoints ease to the selected grip at both ends, and the hands use the same pixel-textured skin and fur material as the body.
  Rebuilding a remote body for clothing or character appearance retains its motion phase, stance state, joint offsets, facing and emote, with the new body's own scale.
  All five other baked clips and the first-person eat clip are unchanged.
