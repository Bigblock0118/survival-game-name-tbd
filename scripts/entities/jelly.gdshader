// A jellyfish's see-through parts (AnimalModels._glass). The water's surface
// doesn't cover them: a see-through thing and see-through water are drawn in
// order of distance, so the whole swarm stood out bright white on top of a
// dark sea (Kyle, 2026-12-28: "way too easy to see them in the water"). Here
// each part fades by the water between it and an eye in the air, and takes
// that water's colour; an eye under water sees the clear bell itself, with
// the water's own fog over it. Look only: game state never reads it.
shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled;

#include "res://scripts/world/dreary.gdshaderinc"
uniform vec4 colour : source_color = vec4(1.0);
uniform float surface_y = -1000.0;   // the sea's drawn surface (AnimalModels.set_sea_surface)
uniform float fade_per_m = 0.9;      // near the sea's own sea_depth_falloff in water.gdshader
uniform float through = 0.35;        // share the surface itself lets through: the sea is cloudy from its first film
uniform vec3 water_colour : source_color = vec3(0.27, 0.36, 0.31);   // its sea_shallow_colour

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float left = 1.0;   // share of the bell that gets through the water
	float eye_y = CAMERA_POSITION_WORLD.y;
	if (eye_y > surface_y && world_y < surface_y) {
		float down = max(0.05, abs((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y));
		float under = surface_y - world_y;
		left = mix(1.0, through, smoothstep(0.0, 0.15, under)) * exp(-under / down * fade_per_m);
	}
	ALBEDO = dreary_look(mix(water_colour, colour.rgb, left));
	ALPHA = colour.a * left;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2 * left;
}
