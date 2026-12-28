// Flames, smoke and glowing coals for a fire (EntityViews._fire_mesh).
// Kinds 0-2 are drawn procedurally (scrolling value noise). kind 0: a flame
// tongue on a quad that turns to face the camera round its own up axis;
// kind 1: a smoke column on such a quad; kind 2: glowing embers on the coal
// heap (normal mesh, no billboard); kind 3: a flame from Block's fire pack
// flipbook (4x4 frames, `flipbook`) on such a quad. Animation uses TIME: it is only a look,
// game state never reads it. `heat` (FireHeat.look, question 3535) colours
// flames and coals by the fire's heat: 0.5 is a wood fire as it was always
// drawn, lower deep red, higher paler and yellow-white.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform int kind = 0;
uniform float seed = 0.0;
uniform float strength = 1.0;   // 0..1: tinder, kindling, full fire
uniform sampler2D flipbook : source_color, filter_linear_mipmap, repeat_disable;
uniform float fps = 18.0;
uniform float heat = 0.5;      // FireHeat.look: 0 cool red, 0.5 a wood fire, 1 yellow-white hot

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

varying float lit_face;   // coals: a little darker on their sides, so lumps read

void vertex() {
	lit_face = 0.62 + 0.38 * clamp(NORMAL.y, 0.0, 1.0);
	if (kind != 2) {
		// Face the camera, turning only round the quad's own up axis.
		vec3 up = MODEL_MATRIX[1].xyz;
		vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz)) * length(MODEL_MATRIX[0].xyz);
		vec3 fwd = normalize(cross(side, up));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	}
}

// A colour shifted by the fire's heat: as it is at 0.5, toward deep red
// below and toward a pale yellow-white above.
vec3 heat_colour(vec3 c, float k) {
	if (k < 0.5) {
		return c * mix(vec3(1.0, 0.45, 0.25), vec3(1.0), k * 2.0);
	}
	float u = (k - 0.5) * 2.0;
	float l = max(c.r, max(c.g, c.b));
	return mix(c, vec3(l) * vec3(1.0, 0.95, 0.82), u * 0.6) * (1.0 + 0.25 * u);
}

// Coals hotter than a wood fire (heat over 0.5): orange, then bright yellow
// (about 0.8, a charcoal fire), then near white (a blown one), so the working
// heat of a kiln or furnace reads by eye (Block, 2026-12-28).
vec3 coal_colour(float k) {
	vec3 orange = vec3(1.0, 0.47, 0.07);
	vec3 yellow = vec3(1.0, 0.82, 0.08);
	vec3 white = vec3(1.0, 0.97, 0.86);
	if (k < 0.8) {
		return mix(orange, yellow, clamp((k - 0.5) / 0.3, 0.0, 1.0));
	}
	return mix(yellow, white, clamp((k - 0.8) / 0.18, 0.0, 1.0));
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	float t = TIME;
	if (kind == 0) {
		float h = 1.0 - UV.y;                 // 0 at the base, 1 at the tip
		float x = (UV.x - 0.5) * 2.0;
		float n = fbm(vec2(x * 2.2 + seed, h * 3.0 - t * 2.4 + seed * 3.1));
		float sway = (vnoise(vec2(seed, t * 1.3)) - 0.5) * 0.35 * h;
		float width = mix(1.0, 0.12, pow(h, 0.7)) * (0.75 + 0.5 * n);
		float body = 1.0 - smoothstep(0.0, width, abs(x - sway));
		float f = body * smoothstep(0.0, 0.08, h) * (1.0 - smoothstep(0.35 + 0.55 * n, 1.0, h));
		f = clamp(f * 1.6 - (1.0 - n) * 0.5 * h, 0.0, 1.0);
		vec3 hot = vec3(1.0, 0.92, 0.65);
		vec3 mid = vec3(1.0, 0.55, 0.12);
		vec3 cool = vec3(0.75, 0.16, 0.03);
		vec3 c = mix(cool, mid, smoothstep(0.1, 0.5, f));
		c = mix(c, hot, smoothstep(0.6, 0.95, f) * (1.0 - h));
		ALBEDO = srgb_to_linear(heat_colour(c, heat)) * 2.2;
		ALPHA = smoothstep(0.12, 0.65, f) * clamp(strength * 1.4, 0.35, 1.0);
	} else if (kind == 1) {
		float h = 1.0 - UV.y;
		float x = (UV.x - 0.5) * 2.0;
		float n = fbm(vec2(x * 1.5 + seed + h * 0.6, h * 2.0 - t * 0.35));
		float width = mix(0.35, 1.0, h);
		float s = (1.0 - smoothstep(0.0, width, abs(x + (n - 0.5) * 0.8 * h))) * n;
		s *= smoothstep(0.0, 0.2, h) * (1.0 - smoothstep(0.4, 1.0, h));
		ALBEDO = srgb_to_linear(vec3(0.58, 0.57, 0.56));
		ALPHA = clamp(s * 0.3 * strength, 0.0, 1.0);
	} else if (kind == 3) {
		float frame = mod(floor(t * fps + seed * 5.0), 16.0);
		vec2 cell = vec2(mod(frame, 4.0), floor(frame / 4.0));
		vec4 c = texture(flipbook, (cell + clamp(UV, vec2(0.002), vec2(0.998))) * 0.25);
		ALBEDO = heat_colour(c.rgb, heat) * 1.6;
		ALPHA = c.a * clamp(strength * 1.3, 0.45, 1.0);
	} else {
		vec2 p = VERTEX.xz * 9.0 + seed;
		float n = fbm(p + vec2(t * 0.15, -t * 0.1));
		float cracks = 1.0 - smoothstep(0.02, 0.09, abs(fbm(p * 1.7) - 0.5));
		float pulse = 0.6 + 0.4 * vnoise(vec2(seed + t * 0.8, p.x * 0.3));
		float glow = clamp(cracks * 0.9 + smoothstep(0.55, 0.8, n) * 0.6, 0.0, 1.0) * pulse;
		vec3 coal = vec3(0.07, 0.05, 0.045);
		vec3 hot = heat_colour(mix(vec3(0.75, 0.12, 0.02), vec3(1.0, 0.55, 0.15), glow), heat);
		float above = clamp((heat - 0.5) * 2.5, 0.0, 1.0);   // past a wood fire
		if (above > 0.0) {
			hot = mix(hot, coal_colour(heat) * (0.8 + 0.2 * glow), above);
			glow = mix(glow, max(glow, 0.35 + 0.65 * n), above);   // less black crust
		}
		ALBEDO = mix(srgb_to_linear(coal), srgb_to_linear(hot) * (2.0 + 0.8 * above), glow * strength) * mix(1.0, lit_face, above);
	}
}
