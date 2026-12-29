# Comfort options, death tips and a shader warm-up (2026-12-28)

Asked for by Block, from an audit's list of small gaps.
Design: [comfort-options.md](../design/comfort-options.md).

## What was built

- "Toggle hold actions" and "Camera motion" in Options, Accessibility.
- A line of advice on the death screen for biting animals, sea stings and other players.
  Bees, cave-ins and the meter causes already had one.
- A warm-up that draws rain, snow and a lit campfire once behind the loading screen.
- The held right-click jobs moved out of `player.gd` into `held_work.gd` (Block's rule on big files).

## Shader warm-up: before and after

Counted with the engine's pipeline monitors on the Vulkan software driver, with empty caches, in a new world.

| First appearance | Pipelines built while drawing, before | After | Surface pipelines, before | After |
|---|---|---|---|---|
| Rain | 6 (7 in a second run) | 0 | 0 | 0 |
| A lit campfire | 0 | 0 | 8 | 2 |

Snow and blizzard built none mid-play either way.
Frame times from a software driver say nothing about a graphics card, so no time saving is claimed.
The first rain and first fire still need timing on a Windows PC with Direct3D 12.

## How it was checked

- `tests/smoke_hold_toggle.gd` and `tests/smoke_death_tips.gd`.
- A script drove the real game under the software driver: one click kept digging with no button down, the next click stopped it, and sneak, sprint, menus, hotbar changes and Shift+E behaved as the design file says.
- Pictures of the Accessibility tab, the death screen and the line above the crosshair were looked at.
