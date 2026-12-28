shader_type canvas_item;
// The picture seen from under water (UnderwaterView; Kyle, 2026-12-28), drawn
// over the world and under the HUD: it wavers, softens and darkens toward
// the edges, and faint shafts of sun slant down round where the sun stands
// over the surface. Look only: game state never reads it.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.0;   // 0..1, how far the look has come in
uniform mat3 cam_basis;
uniform vec2 half_tan = vec2(1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float shafts = 0.0;
uniform vec3 shaft_colour : source_color = vec3(0.6, 0.9, 0.8);

void fragment() {
	vec2 uv = SCREEN_UV;
	// Waver, dying out at the rim so nothing is read from off the screen.
	vec2 rim = smoothstep(vec2(0.0), vec2(0.06), uv) * smoothstep(vec2(0.0), vec2(0.06), 1.0 - uv);
	vec2 sway = vec2(sin(uv.y * 13.0 + TIME * 1.3) + 0.5 * sin(uv.y * 29.0 - TIME * 1.9),
		cos(uv.x * 11.0 + TIME * 1.1) + 0.5 * cos(uv.x * 23.0 + TIME * 1.7));
	uv += sway * vec2(0.0016, 0.0022) * rim.x * rim.y * amount;
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float edge = clamp(dot(d, d) * 0.5, 0.0, 1.0);
	// Eyes open in water see softly, worst toward the edges.
	vec2 px = SCREEN_PIXEL_SIZE * (0.8 + 2.2 * edge) * amount;
	vec3 c = texture(screen_tex, uv).rgb * 0.4;
	c += texture(screen_tex, uv + vec2(px.x, px.y)).rgb * 0.15;
	c += texture(screen_tex, uv + vec2(-px.x, px.y)).rgb * 0.15;
	c += texture(screen_tex, uv + vec2(px.x, -px.y)).rgb * 0.15;
	c += texture(screen_tex, uv + vec2(-px.x, -px.y)).rgb * 0.15;
	if (shafts > 0.002) {
		// Rays fan out from where the sun stands as seen through the
		// surface: streaks by the angle round that line, strongest near it.
		vec3 ray = normalize(cam_basis * vec3(d.x * half_tan.x, -d.y * half_tan.y, -1.0));
		vec3 to_sun = normalize(vec3(sun_dir.x * 0.75, max(0.67, sun_dir.y), sun_dir.z * 0.75));
		vec3 side = normalize(cross(to_sun, vec3(0.0, 0.0, 1.0)));
		vec3 fore = cross(side, to_sun);
		float a = atan(dot(ray, side), dot(ray, fore));
		float streak = sin(a * 9.0 + TIME * 0.23) * sin(a * 17.0 - TIME * 0.31) + 0.6 * sin(a * 31.0 + TIME * 0.4) * sin(a * 5.0 - TIME * 0.17);
		float near = max(0.0, dot(ray, to_sun));
		float off = sqrt(max(0.0, 1.0 - near * near));   // the streaks meet at the sun: ease them out there
		float glow = pow(near, 3.0) * smoothstep(0.0, 0.6, off) * (1.0 - 0.45 * smoothstep(0.7, 1.0, near));   // faint, not a starburst, straight at the sun
		c += shaft_colour * shafts * smoothstep(-0.2, 1.4, streak) * glow * amount;
	}
	c *= 1.0 - 0.5 * amount * smoothstep(0.25, 1.0, edge);
	COLOR = vec4(c, 1.0);
}
