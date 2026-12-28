// Light rippling over the bed, seen from under water (UnderwaterView; Kyle,
// 2026-12-28). One sheet over the whole screen that finds the place in the
// world behind each pixel from the depth buffer and brightens or dims it in
// the moving net of light a rippled surface throws. It goes with depth under
// the surface and with distance, as the murk takes over.
shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://scripts/world/world_origin.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec2 carried = vec2(0.0);   // how far the current has carried the net (m, within one tile)
uniform float strength = 0.0;
uniform float surface_y = 0.0;
uniform float fog_density = 0.2;
uniform float fade_m = 9.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);

const float TILE_M = 3.2;   // the net repeats this often (a whole share of the floating origin's 512 m)

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// A net of light: sine waves folded into each other, repeating every 1.
float net(vec2 uv, float t) {
	vec2 p = mod(uv * TAU, TAU) - 250.0;
	vec2 i = p;
	float c = 1.0;
	for (int n = 0; n < 4; n++) {
		float s = t * (1.0 - 3.5 / float(n + 1));
		i = p + vec2(cos(s - i.x) + sin(s + i.y), sin(s - i.y) + cos(s + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + s) / 0.005), p.y / (cos(i.y + s) / 0.005)));
	}
	c = 1.17 - pow(c / 4.0, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.0);
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	vec3 at = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz + world_origin;
	float under = surface_y - at.y;
	float k = strength * exp(-length(v.xyz) * fog_density) * step(0.0000001, d)
		* smoothstep(0.0, 0.3, under) * (1.0 - smoothstep(fade_m * 0.3, fade_m, under));
	float light = 0.0;
	if (k > 0.002) {
		// Slanted down from the surface the way the sun's light comes in,
		// bent steeper by the water, so it runs down a bank's side too.
		vec2 lean = sun_dir.xz / max(0.5, sun_dir.y) * 0.6;
		light = net((at.xz - carried + lean * under) / TILE_M, TIME * 0.55);
	}
	ALBEDO = vec3(1.0 + k * (light * 2.2 - 0.3));
}
