// Block faces: one Texture2DArray layer per block texture (BlockTextures).
// UV.x carries the layer from the mesher; texture coordinates come from the
// world position, 1 texture per 1 m block face, so a 0.5 m cell shows the
// matching quarter and cells line up with whole blocks. The vertex colour
// carries face shade and per-block tint (and the flat material colour on
// untextured faces, which sample layer 0, plain white). UV.y shifts side
// textures up (0.5 on a half-height ground block's sides, so its top edge
// shows the top of the side texture, such as the grass fringe). The vertex
// colour's alpha is the daylight share underground (caves), used as AO.
shader_type spatial;

uniform sampler2DArray blocks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Ground wetness 0..1 after rain (WeatherView from Weather.ground_wet):
// upward faces darken and turn glossier, sides a little.
global uniform float rain_wet;
#include "res://scripts/world/season.gdshaderinc"
// Lying snow (Snow, SnowView; question 200): its depth in cm, and a cover map
// around the camera (R = height of the highest thing covering each 1 m
// column, from cover_origin over cover_size metres). A top face at or above
// its column's cover height is open to the sky and gets the snow.
uniform float snow_cm = 0.0;
uniform sampler2D cover : filter_nearest, repeat_disable;
uniform vec2 cover_origin = vec2(0.0);
uniform float cover_size = 96.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying flat float layer;
varying flat float voff;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	layer = UV.x;
	voff = UV.y;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float snow_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float snow_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x),
		mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv;
	vec3 n = world_normal;
	if (abs(n.y) > 0.5) {
		uv = vec2(world_pos.x, world_pos.z);
	} else if (abs(n.x) > 0.5) {
		uv = vec2(n.x > 0.0 ? -world_pos.z : world_pos.z, -(world_pos.y + voff));
	} else {
		uv = vec2(n.z > 0.0 ? world_pos.x : -world_pos.x, -(world_pos.y + voff));
	}
	vec3 tex = texture(blocks, vec3(uv, layer)).rgb;
	tex = season_dry(season_spring_grass(tex));   // fresh in early spring (question 910), straw in autumn and winter (question 202)
	float wet = rain_wet * (n.y > 0.5 ? 1.0 : 0.35);
	ALBEDO = tex * srgb_to_linear(COLOR.rgb) * (1.0 - 0.32 * wet);
	ROUGHNESS = mix(0.95, 0.45, wet);
	SPECULAR = mix(0.3, 0.45, wet);
	// Daylight reaching this face underground (caves, question 661; the
	// mesher's Caves.shade_vertices): sky light only, so a torch or fire
	// still lights the rock fully.
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	if (snow_cm > 0.05 && n.y > 0.5) {
		vec2 cuv = (world_pos.xz - cover_origin) / cover_size;
		if (cuv.x >= 0.0 && cuv.y >= 0.0 && cuv.x < 1.0 && cuv.y < 1.0
				&& world_pos.y >= texture(cover, cuv).r - 0.02) {
			// Patchy at first, whole once it is a few cm deep.
			float patch = snow_noise(world_pos.xz * 1.3) * 0.6 + snow_noise(world_pos.xz * 4.1) * 0.4;
			float cover_share = smoothstep(0.0, 1.0, snow_cm / 6.0 - patch * 0.9 + 0.2);
			vec3 snow = vec3(0.86, 0.89, 0.93) * (0.94 + 0.06 * snow_noise(world_pos.xz * 9.0));
			ALBEDO = mix(ALBEDO, snow, clamp(cover_share, 0.0, 1.0));
			ROUGHNESS = mix(ROUGHNESS, 0.8, cover_share);
		}
	}
}
