// Heat haze over a hot fire (Block, question 3535: a fire's heat shows as
// colour and shimmer; FireMeshes._shimmer). A quad that turns to face the
// camera round its own up axis, like the flames, and draws what is behind it
// moved a little by rising noise. One material for every fire; how strong it
// is comes per fire from the instance uniform `amount` (FireHeat.shimmer).
// It draws before the flames (render_priority below theirs), so they stay on
// top; the screen copy it reads holds only solid things. Look only: game
// state never reads it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
instance uniform float amount = 0.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz)) * length(MODEL_MATRIX[0].xyz);
	vec3 fwd = normalize(cross(side, up));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float h = 1.0 - UV.y;   // 0 at the base, 1 at the top
	float x = (UV.x - 0.5) * 2.0;
	float edge = (1.0 - smoothstep(0.35, 1.0, abs(x))) * smoothstep(0.0, 0.2, h) * (1.0 - smoothstep(0.5, 1.0, h));
	float t = TIME;
	vec2 n = vec2(vnoise(vec2(UV.x * 7.0, UV.y * 5.0 + t * 2.1)) - 0.5,
		vnoise(vec2(UV.x * 5.0 + 7.3, UV.y * 7.0 + t * 2.7)) - 0.5);
	// Screen-space offset, smaller with distance so far fires shimmer as little.
	float near_k = clamp(3.0 / max(0.5, -VERTEX.z), 0.15, 1.0);
	vec2 off = n * 0.014 * amount * edge * near_k;
	ALBEDO = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	ALPHA = edge * clamp(amount * 2.0, 0.0, 1.0);
}
