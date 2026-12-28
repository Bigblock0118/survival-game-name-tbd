// The cloud deck (WeatherView): drawn on the inside of a sphere around the
// camera, just inside the camera's far plane, as if on a layer `height_km`
// up. Coverage follows Weather's cloud (`cover` 0-1), the deck drifts with
// the wind (`offset`, km, moved by WeatherView), thick cloud turns grey
// underneath, and `flash` lights it up when lightning strikes. Colours come
// from the sky's light (WeatherView.set_light). Kept out of the sky shader
// so its moving doesn't redraw the sky's reflection map every frame.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_front, fog_disabled, shadows_disabled;

uniform float cover = 0.3;
uniform vec2 offset = vec2(0.0);
uniform float height_km = 1.5;
uniform vec3 lit_col : source_color = vec3(0.95, 0.95, 0.97);
uniform vec3 dark_col : source_color = vec3(0.45, 0.47, 0.5);
uniform float flash = 0.0;
uniform float veil = 0.0;   // 0-1 lost in a blizzard's snow-filled air, `veil_col` (linear)
uniform vec3 veil_col = vec3(0.5);

varying vec3 dir;

void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += vnoise(p) * amp;
		p = p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec3 d = normalize(dir);
	if (d.y <= 0.01) {
		discard;
	}
	vec2 p = d.xz / (d.y + 0.05) * height_km + offset;
	float n = fbm(p * 0.7);
	float th = mix(0.78, 0.18, clamp(cover, 0.0, 1.0));
	float dens = smoothstep(th, th + 0.22, n);
	// Thicker cloud shades darker underneath; a full deck is grey all over.
	float shade = clamp(smoothstep(th + 0.05, th + 0.45, n) * (0.4 + 0.6 * cover), 0.0, 1.0);
	vec3 col = mix(lit_col, dark_col, shade) + vec3(flash) * (0.6 + 0.4 * dens);
	float fade = smoothstep(0.02, 0.22, d.y);
	ALBEDO = mix(col, veil_col, veil);
	ALPHA = mix(dens * fade * 0.96, 1.0, veil);
}
