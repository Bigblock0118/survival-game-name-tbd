# Snow and low-sun graphics card cost (2026-12-23)

Block's F10 runs on `main` 4a48370 (High, co-op host) showed two graphics card costs: a snowy night at 15.35 ms a frame against 4.4 to 4.7 ms at noon and on a snowless night, and a sunset storm whose shadow pass drew 15.5 M triangles a frame against 1.7 to 2.3 M at noon, with about twice the graphics card time (8.3 ms).
The thread "Cut snow and low-sun GPU cost" measured both on lavapipe and built the cuts that keep the picture the same.
Block chose the low-sun cut on a card (question 3300): one shadow split while the light is below 5°, built in the same pull request.

## How it was measured

Lavapipe (Vulkan on the processor, Forward+, the game's own lighting), High, the real game after 60 s of loading at the test start spot (latitude about 2°), 160 x 90 to 480 x 270.
The game clock was held at chosen hours and the weather held with the F6 presets (`Climate.set_weather_override`).
Each row read the camera's and the shadow pass's draws and triangles (`viewport_get_render_info`) and the frame's time on the "graphics card" (`viewport_get_measured_render_time_gpu`); `--gpu-profile` split that time by render pass.
Lavapipe times are seconds, not milliseconds, and it rasterises on the processor, so they compare parts with each other, not with a real card.

## Snow

At midnight with a high moon, the same view, the graphics card's time was within lavapipe's noise (about ±1 s of 4 s) in every case: clear 3.9 s, snowing 4.0 s, snowflakes hidden 4.9 s, lying snow off 3.9 s, 10 cm of lying snow 4.3 s, clouds hidden 3.9 s.
The 4,000 flakes are 8,000 triangles; the lying snow is a few noise lookups on top faces.
So snow itself costs nothing measurable here.
The coordinator later found that a second copy of the game was running on the same PC as a co-op client during Block's snow run, sharing the card, and a clean heavy-rain night (one copy) took 4.73 ms; so the 15.35 ms reading was very likely the second copy, not snow.

## Shadows from a light that gives no light (built)

The sun and moon are one `DirectionalLight3D`.
When neither gives light (the sun just under the horizon, the moon set, or a new moon), `WorldLighting` set its energy to 0 but left its shadows on, and Godot draws a shadowed light's shadow pass whatever its energy.
On a moonless night that pass was 2.3 M triangles and about 410 draws, and turning it off halved the frame's graphics card time on lavapipe (4.0 s to 2.1 s).
Now `WorldLighting.update` turns the light's shadows on only while the Shadows option is on and the light's energy is above 0 (`shadows_on`).
A light with no energy adds nothing to any pixel, so the picture is the same.

## The drops' ground map (built)

Rain and snow stop on whatever is overhead through a `GPUParticlesCollisionHeightField3D` that follows the camera.
It was set to update always, so Godot drew the scene again from above into it every frame in every weather, about 0.3 to 0.5 s of 7.5 s on lavapipe (about 5 %).
Now `WeatherView._collide` keeps it updating only while rain or snow falls, and for the flakes' lifetime after (the last flakes still land on roofs); in dry weather it stands still and is not drawn.
It changes nothing on screen: nothing collides with it when no drops fall.

## The low sun (question 3300)

At the start spot, sweeping the camera round, a low sun drew only a little more in the shadow pass than noon: 1.1 to 2.4 M triangles at noon, 1.3 to 3.1 M at a 3.9° sun.
But at a 2.1° sun the shadow pass took about twice the time with the same triangles (yaw 0: 4.2 s at noon, 9.0 s at 2.1°, 2.27 and 2.04 M triangles).
So the low-sun cost here is filling the shadow map, not triangles: a grazing sun sees the sides of the land's steps, trees and hills face on, many deep along each ray.
In thick forest (61 trees in a 48 m square) the shadow pass drew 9.7 to 10.7 M triangles even at noon, so Block's 15.5 M at sunset may be partly the place; his noon runs were in other places.

Ways to cut it, at the same spot and a 2.1° sun (shadow pass time on lavapipe):

| As now (two splits, 4096 map) | One split | Two splits, 2048 map |
|---|---|---|
| 7.1 s | 1.5 s | 1.85 s |

Both change how shadows look (one split: blurrier shadows near the player; a smaller map: blurrier shadows everywhere), so they went to Block with preview pictures (question 3300).
In the previews at a 2° and a 4° sun the three looked nearly the same.
Block chose one split (2026-12-23): below `sun.one_split_below_deg` (5°, `data/lighting.json`) the sun or moon casts its shadows in one split, and two splits come back above it.
The low sun lasts about a minute of real time at each sunrise and sunset (a game day is 48 minutes).

## Checks

- `smoke_world_lighting`: over a whole day the light casts shadows exactly while it gives light, the Shadows option off still turns them off at noon, and on again brings them back.
- `smoke_world_lighting`: over a whole day a lit light below 5° casts its shadows in one split and a higher one in two.
- `smoke_wind`: in dry weather the ground map stands still; while snow falls it follows the camera and updates every frame; it keeps going while the last flakes land and then stops.
