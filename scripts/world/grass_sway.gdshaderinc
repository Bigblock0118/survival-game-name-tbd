// Tall grass in the wind (included by tall_grass.gdshader and
// tall_grass_back.gdshader; globals set by WeatherView from Wind). Blades
// lean downwind by their height above the clump's base, gusts push them
// further, and each clump sways at its own phase.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;
#include "res://scripts/world/season.gdshaderinc"

void vertex() {
	// Height above the clump's base in metres (pack meshes come in their
	// own units, scaled by the instance transform).
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hh = clamp(wp.y - MODEL_MATRIX[3].y, 0.0, 1.6);
	float ph = dot(MODEL_MATRIX[3].xz, vec2(0.41, 0.23));
	float wave = sin(TIME * 1.9 + ph + dot(wp.xz, wind_dir) * 0.35);
	float sway = (wind_strength * (0.7 + 0.3 * wave) + wind_gust) * 0.22 + 0.025 * sin(TIME * 2.3 + ph * 2.0);
	vec3 disp = vec3(wind_dir.x, 0.0, wind_dir.y) * sway * hh * hh;
	disp.y = -length(disp.xz) * 0.35 * hh;
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += vec3(dot(m[0], disp) / dot(m[0], m[0]), dot(m[1], disp) / dot(m[1], m[1]), dot(m[2], disp) / dot(m[2], m[2]));
}

void fragment() {
	ALBEDO = season_dry(COLOR.rgb);   // straw in autumn and winter (question 202)
	ROUGHNESS = 1.0;
}
