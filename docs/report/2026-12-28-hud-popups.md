# Smaller popups (Block, 2026-12-28)

Block asked for popups and hints that are "sleeker and far less screen-blocking without losing useful info".
This branch builds on the HUD pass of pull request 1130.

- The crosshair prompt is a see-through pill as wide as its words, with a short work bar, one state line and at most two actions; Shift, or working a piece, shows the rest.
- Pickups are small picture lines, refusals have a terracotta edge, and thoughts sit unboxed above the hotbar.
- The step and tip card is at the bottom right and shows one tip at a time; the step's sentence shows only when the player is stuck.
- Meters that need no attention shrink to their pictures.
  This is newer than Block's wish that the bars keep numbers, so a bar that shows always has its number.
  Block OK'd it from before and after pictures.
- The fading "F1 / Tab / G" line under the clock was already gone with pull request 1130.

Saves and co-op messages are unchanged in shape: no save version bump and no new RPC.
A co-op host puts an invisible mark in front of a refusal's text so the client can colour it.

Tested: `tests/smoke_hud_popups.gd` and the HUD, hint and step steps.
Not tested: a real co-op game and a real gamepad.
