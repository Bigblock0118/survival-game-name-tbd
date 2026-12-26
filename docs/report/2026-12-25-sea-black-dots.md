# Black dots over the far sea (2026-12-25)

Kyle saw small pure black dots on the sea near the horizon ("black dots when you look out to sea").
The dots were exactly black with no fog over them, two pixels across, which is what a broken (infinite or not-a-number) pixel looks like once fog and bloom spread it.
Godot 4.8 lights in half floats where the graphics card supports them (`EXPLICIT_FP16` in `scene_forward_lights_inc.glsl`), and a half float holds at most 65,504.
Water's roughness is 0.12, and at a grazing view (the far sea) the GGX highlight (`cNdotL * D * F * G` times the sun's light) can pass that, so a few far pixels came out infinite.
The fix: `water.gdshader` raises the roughness of water seen at less than `graze_cos` (0.2) to its surface, up to `graze_roughness` (0.3) seen edge-on, which keeps the highlight in range; nearer water and water seen from above are unchanged.
The software renderer (lavapipe) lights in full floats, so it never showed the dots: 14 sea views at low and high sun, clear, cloudy and gale, had no black pixel before or after, and the sun's glitter path looks the same.
Kyle's GPU tour of the all-PRs build (2026-12-26, Radeon on Direct3D 12) still showed dots, all exactly on the horizon line, one with a bloom halo round it (a far too bright pixel).
So the fix goes further: a ripple tipped away from the eye left the surface seen at no angle at all, where the lighting's visibility term divides by almost nothing, so the normal is now turned towards the eye until it is seen at least at `graze_min_cos` (0.03), and the shine (`SPECULAR`) fades out below that angle.
On the software renderer the low-sun glitter path and the far sea look the same as before.
It still needs a look on Kyle's graphics card.
No save version change.
