---
name: add-motion
description: Add or tune a tool, hand or crafting motion in first and third person and check it on a contact sheet. Use when a branch changes data/motions.json, the motion pack, the first-person hands or what motion an action plays.
---

# Add or tune a motion

The design is `docs/design/action-animations.md`.

## Where it lives

- `data/motions.json` "motions": `impact` (when the blow lands, 0 to 1), `min_s`, `max_s`, `fp` keys `[t, [x, y, z] metres, [x, y, z] degrees]` for the held tool, `tp` keys `[t, {joint: [x, y, z] degrees}]` for the body.
  Keys have `t` rising between 0 and 1; rest is implied at both ends.
- What plays it: `by_action`, then `by_item`, the tool form in `by_form`, `by_kind`, then `default` (`ActionMotions.pick`).
- chop, dig, knap, drill, throw and eat are baked from the motion pack and replace the hand-made ones.
  Change the pack or `tools/animation/bake_motion_pack.gd`, never `data/motion_pack.json` by hand, and bake again:
  ```
  godot --headless --path . -s res://tools/animation/bake_motion_pack.gd
  ```
  Bake again too after changing where the tool is held (`RemotePlayers.HELD_POS`/`HELD_ROT`, `ActionFeedback.TOOL_ROOT`, `FpHands`, `HeldModels`' tilt).
- First-person keys that stand in for a baked motion's own go in "fp_override".
  An axe-like tool whose head isn't forward at rest gets an "fp_head_turn" row.

## A new motion or kind

- A motion that runs on while its button is held takes a row in "loops", `[from, to]` with matching poses at both ends (`MotionFlow`); "linear" keys play without easing.
- A kind of work that others should see with its own stance or motion goes in `WorkPose.of` and `data/motions.json` "work_poses": its low stance under "stances", and "over", how far the hand sits above the piece at impact (`WorkFit` fits the body to the height).
- A new kind of action goes in `ActionMotions.KINDS` and `by_kind`, or `GameData` warns and every smoke step fails in setup.
- Player code plays it with `feedback.play_motion` and emits `acted`; a `request_*` that others should see goes in `NetSession.ACTIONS`.

## Weight and hands

- A blow is slow to wind up and fast into `impact`: put the last wind-up key well before it and check the gap on the sheet.
- With `data/motions.json` "impact_feel", a striking hand-made motion takes `"snap": true`, a motion gets a row or takes "default", one with no blow gets a zero row, and swing sounds and chips fire at `impact`.
  Baked motions ignore "snap".
- The forearms run from the fist out of the bottom of the view and never point at the camera (`FpHands`, `data/motions.json` "fp_hands"); this holds for baked motions too.

## Look at it

Six frames (t = 0, 0.2, impact, 0.6, 0.8, 1), first person and third person from front and side:

```
godot --path . --rendering-driver vulkan -s res://tools/animation/motion_strip.gd -- --motion=chop --out=chop.png
godot --headless --path . -s res://tools/animation/motion_strip.gd -- --list
```

Add `--item=ID` for another tool, `--view=fp` or `tp` for one view.
With no display, put `xvfb-run -a -s "-screen 0 1280x720x24"` in front, with lavapipe where there is no graphics card.
Make a sheet before and after, and show both to Block or Kyle before the pull request leaves draft.
The sheet shows the pose only, not timing or a hit stop: for those, play it (skill `run-game-mcp` on a PC).

## Check

```
godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_motions,smoke_motion_pack,smoke_fp_hands_join
```
