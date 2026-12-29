// The sky (world lighting, asked for by Block): a gradient from the horizon
// to the top, a glow round the sun at dawn and dusk, the sun's disc, the moon
// with its phase (lit on the side facing the sun, so the phases come out of
// where the two are) and stars that fade in as it gets dark. Colours and
// directions are set by WorldLighting from SkyLight; nothing here reads time.
// The radiance pass (for reflections) skips the discs and stars.
shader_type sky;

uniform vec3 sky_top : source_color = vec3(0.30, 0.50, 0.82);
uniform vec3 sky_horizon : source_color = vec3(0.70, 0.78, 0.86);
uniform vec3 ground : source_color = vec3(0.30, 0.29, 0.27);
// The light the sunlit ground throws back up (linear), in place of the ground's
// drawn colour in the map the ambient light reads (WorldLighting.bounce).
uniform vec3 bounce = vec3(0.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float sun_size = 1.0;
uniform float moon_size = 1.0;
uniform float stars = 0.0;
// The turning sky (Kyle, 2026-12-24): the field turns round the still star by
// star_turn (radians) at the sky's latitude star_lat (radians); named_stars
// are the still star and the groups round it, as world directions (xyz) and
// brightness (w), worked out by SkyLight.named_stars.
uniform float star_turn = 0.0;
uniform float star_lat = 0.785;
uniform vec4 named_stars[16];
uniform int named_count = 0;
uniform float glow = 1.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 top = to_linear(sky_top);
	vec3 hor = to_linear(sky_horizon);
	vec3 col;
	if (d.y >= 0.0) {
		col = mix(hor, top, pow(clamp(d.y, 0.0, 1.0), 0.55));
	} else {
		col = mix(hor, AT_CUBEMAP_PASS ? bounce : to_linear(ground), clamp(-d.y * 4.0, 0.0, 1.0));
	}
	// Glow round the sun, strongest low over the horizon (dawn and dusk).
	vec3 sd = normalize(sun_dir);
	float cs = dot(d, sd);
	float low = 1.0 - smoothstep(0.0, 0.45, abs(sd.y));
	float near_h = 1.0 - smoothstep(0.0, 0.5, abs(d.y));
	vec3 sc = to_linear(sun_color);
	col += sc * pow(max(cs, 0.0), 6.0) * 0.45 * low * near_h * glow * step(-0.25, sd.y);
	col += sc * pow(max(cs, 0.0), 64.0) * 0.6 * step(-0.05, sd.y);

	if (!AT_CUBEMAP_PASS) {
		float night = clamp(stars, 0.0, 1.0);
		// Stars: a fixed field on a grid of directions, twinkle-free (no TIME,
		// so the sky only redraws when the light changes).
		if (night > 0.0 && d.y > 0.0) {
			// Into the turning sky's frame: east, the equator on the meridian
			// and the pole, then turned back by star_turn, so the field stays
			// fixed among the stars while they go round the pole.
			vec3 pole = vec3(0.0, sin(star_lat), -cos(star_lat));
			vec3 mer = vec3(0.0, cos(star_lat), sin(star_lat));
			float e_ = d.x;
			float m_ = dot(d, mer);
			float c_ = cos(star_turn);
			float s_ = sin(star_turn);
			vec3 q = vec3(c_ * m_ - s_ * e_, s_ * m_ + c_ * e_, dot(d, pole));
			vec3 g = q * 220.0;
			vec3 cell = floor(g);
			float h = hash(cell);
			if (h > 0.985) {
				vec3 c = cell + 0.5 + (vec3(hash(cell + 1.7), hash(cell + 3.1), hash(cell + 5.3)) - 0.5) * 0.6;
				float dist = length(g - c);
				float b = (h - 0.985) / 0.015;
				float s = smoothstep(0.45, 0.0, dist) * (0.35 + 1.6 * b * b);
				col += vec3(0.85, 0.9, 1.0) * s * night * smoothstep(0.0, 0.25, d.y);
			}
			// The named stars, a little bigger and brighter than the field.
			for (int i = 0; i < named_count; i++) {
				vec3 nd = named_stars[i].xyz;
				float a = acos(clamp(dot(d, nd), -1.0, 1.0));
				if (a < 0.006) {
					float b = named_stars[i].w;
					col += vec3(0.95, 0.95, 1.0) * smoothstep(0.0045, 0.0, a) * (1.6 + 2.0 * b) * night * smoothstep(0.0, 0.2, d.y);
				}
			}
		}
		// Sun disc.
		float sun_r = 0.0095 * sun_size;
		float sun_a = acos(clamp(cs, -1.0, 1.0));
		if (sun_a < sun_r * 1.6) {
			float disc = smoothstep(sun_r, sun_r * 0.8, sun_a);
			col = mix(col, sc * 30.0, disc);
		}
		// Moon disc: rebuild the sphere's normal under each pixel and light it
		// from the sun, which gives the phase; the dark side stays faintly
		// visible (earthshine) and hides the stars behind it.
		vec3 md = normalize(moon_dir);
		float moon_r = 0.0105 * moon_size;
		float ma = acos(clamp(dot(d, md), -1.0, 1.0));
		if (ma < moon_r && md.y > -0.05) {
			vec3 right = normalize(cross(md, abs(md.y) > 0.99 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
			vec3 up = cross(right, md);
			vec2 p = vec2(dot(d - md, right), dot(d - md, up)) / moon_r;
			float z = sqrt(max(0.0, 1.0 - dot(p, p)));
			vec3 n = normalize(p.x * right + p.y * up - z * md);
			float lit = smoothstep(-0.05, 0.12, dot(n, sd));
			// A few darker seas on the face.
			float sea = 0.82 + 0.18 * smoothstep(0.25, 0.6, length(p - vec2(-0.25, 0.2)))
				* smoothstep(0.2, 0.5, length(p - vec2(0.3, -0.15)));
			float edge = smoothstep(1.0, 0.9, length(p));
			vec3 face = vec3(0.92, 0.93, 0.98) * sea * (lit * 2.2 + 0.015);
			col = mix(col, face, edge * clamp(0.35 + lit + night, 0.0, 1.0));
		}
	}
	COLOR = col;
}
