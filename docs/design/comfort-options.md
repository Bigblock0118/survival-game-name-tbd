# Comfort options and death tips (current design)

Asked for by Block (2026-12-28, from an audit's list of ergonomics and safety nets).
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

## Toggle hold actions

- Options → Accessibility → "Toggle hold actions" (`accessibility/hold_toggle`, off by default).
- With it on, one press keeps a held action going until the next press: swinging, mining and sweeping a workpiece (left click), the great wheel, grindstone, harpoon line and drop spindle (right click), drinking, scooping and pumping bellows (E), joining, taking apart and map marking (R), sprint and sneak.
- The press that stops it does nothing else.
- Knapping and carving strikes, hits on animals and people, throwing, eating (hold right click), guarding, taking a thing up (hold E) and making camp stay press by press or a true hold.
- At an optional crafting step the latch ends, so the step is never left out by itself: a right click then does it to the end, a left click leaves it out.
- Latched work ends by itself when nothing is left to do, the work is refused, nothing has happened for 3 s, another hotbar slot is taken in hand, you aim at another thing while using E, a menu opens or you fall asleep.
- Sprint ends when you stop walking, or after 2 s if you never set off; sneak stays until pressed again and ends off the ground (climbing, swimming, flying).
- Another key or click made while Shift or Ctrl is still down (Shift+E, Ctrl+Q) leaves sprint and sneak as they were.
- A gamepad's sprint and sneak already flip (`PadInput`), so their keys are not flipped a second time (`PadInput.META_SENT`).
- A small line above the crosshair says what is latched and how to stop it (`HoldNote`), in the player's own keys.
- It is all on the player's own screen: the authority gets the same requests a held button sends, so co-op needs nothing.

`HoldToggle` (`scripts/player/hold_toggle.gd`) keeps the latches; `HeldWork` (`scripts/player/held_work.gd`) holds the held right-click jobs and decides from the player what may latch.
Player code asks `holds.down(button, raw)` where it used to ask whether a button was down; a new held action does the same and latches on the press that starts it.
Checked by `tests/smoke_hold_toggle.gd`.

## Camera motion

- Options → Accessibility → "Camera motion" (`accessibility/camera_motion`, 0 to 100%, 100% by default).
- It scales how far the view moves by itself: the jolt of a hit taken, the dip of a landing, the dizzy sway, and the view angle opening at a sprint or closing under a load (`MoveFeel.fov`).
- It also scales the view's dip and roll when your own blow lands (`Player._set_kick`; the hit stop and the sounds stay) and the hands' walking bob and lag behind a turn (`HandCarry`; their breathing at rest stays).
- The view easing up over a half-block step is left alone, since it takes motion away.
- Mouse and stick look, and the camera's place on the body, are never scaled.
- A new effect that moves the view by itself (or the hands with your walking) multiplies by `GameSettings.camera_motion()`.

## Death tips

- The death screen gives one line of advice under the cause (`DeathScreen.tip_for`).
- Every meter cause, every other harm and every animal that can hurt has its own line, and a death by another player has one about shields and armour.
- `tests/smoke_death_tips.gd` fails when a new cause has no line.

## Shader warm-up behind the loading screen

- The graphics card builds a shader pipeline the first time it draws a thing, which can hold that one frame, above all on Windows with Direct3D 12.
- `ShaderWarmup` (`scripts/world/shader_warmup.gd`, added in `WorldStart.surroundings`) waits until the loading screen lets the world be drawn, stands rain, splashes, snow, blizzard flakes, the cloud deck, the rain's ground map and a lit campfire in front of the camera for 3 frames under the screen, and frees itself.
- It shares the real effects' meshes and materials, so the pipelines are the ones used later.
- A new effect that first appears in the middle of play, and builds a pipeline when it does, is added to `ShaderWarmup.build`.
- To see whether one does, read `RenderingServer.get_rendering_info(RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)` and `..._SURFACE` before and after it first appears, on a Vulkan or Direct3D 12 renderer (the OpenGL renderer has no pipelines).
- Not covered: water first seen far from the start, and anything a mod adds.
