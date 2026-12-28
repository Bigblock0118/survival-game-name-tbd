// Snow blowing past in a blizzard (BlizzardSnow): each particle is a wide,
// ragged sheet of driven snow that faces the camera, cut into the game's
// square pixels. It thins out where it meets the ground or a tree, close to
// the eye (so none fills the screen flat) and at both ends of its life.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.93, 0.95, 1.0);
uniform float light = 1.0;
uniform float thick = 0.5;       // alpha of the densest part
uniform vec2 size_m = vec2(7.0, 3.2);
uniform float px_m = 0.09;       // size of its square pixels
uniform float soft_m = 0.8;
uniform float near_m = 1.2;
uniform float full_m = 4.0;

varying flat float seed;
varying flat float life;
varying float view_z;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.61803);
	life = INSTANCE_CUSTOM.y;
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xy += VERTEX.xy * size_m * (0.7 + 0.6 * seed);
	VERTEX = c.xyz;
	view_z = -c.z;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 cells = size_m / px_m;
	vec2 uv = (floor(UV * cells) + 0.5) / cells;
	vec2 p = uv * size_m + vec2(seed * 91.0, seed * 37.0 + life * 1.5);
	// Long along the wind, thin across it.
	float n = vnoise(p * vec2(0.55, 1.5)) * 0.6 + vnoise(p * vec2(1.6, 4.5)) * 0.28 + hash(floor(p / px_m)) * 0.12;
	vec2 e = abs(uv * 2.0 - 1.0);
	float edge = (1.0 - e.x * e.x) * (1.0 - e.y * e.y);
	float a = smoothstep(0.28, 0.8, n * (0.35 + 0.9 * edge)) * smoothstep(0.0, 0.25, edge);
	a *= smoothstep(0.0, 0.2, life) * smoothstep(1.0, 0.75, life);
	a *= smoothstep(near_m, full_m, view_z);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	a *= clamp((-back.z / back.w - view_z) / soft_m, 0.0, 1.0);
	ALBEDO = tint * light;
	ALPHA = a * thick;
}
