// The season's look (question 202; SeasonLook sets `season_look` from the
// calendar each frame, see project.godot [shader_globals]):
//   x  autumn, 0 to 1 over the autumn and 1 through the winter;
//   y  bare from the winter, 1 at the end of winter, 0 once the spring's
//      leaves are out (the new leaves are paler while it falls);
//   z  how dry and straw-coloured grass is, 0 to 1.
// A deciduous species' leaves turn its autumn colour from turn.x to turn.y
// of the autumn and fall from turn.z to turn.w.
global uniform vec4 season_look;

float season_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// How green a colour is (0 for bark, earth, straw; 1 for leaves and grass).
float season_green(vec3 c) {
	return clamp((c.g - max(c.r, c.b)) * 14.0, 0.0, 1.0);
}

// A leaf colour in this season: turned toward `autumn_col` (kept at the leaf's
// own brightness, varied a little by `n`, 0..1 per leaf), pale in spring.
vec3 season_leaf_colour(vec3 c, vec3 autumn_col, vec4 turn, float n) {
	float t = smoothstep(turn.x, turn.y, season_look.x + (n - 0.5) * 0.25);
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 a = autumn_col * (lum / max(dot(autumn_col, vec3(0.3, 0.55, 0.15)), 0.001));
	a *= mix(0.8, 1.15, n);
	vec3 young = mix(c, vec3(lum * 1.1, lum * 1.25, lum * 0.55), 0.35);
	c = mix(c, young, clamp(season_look.y * 1.6, 0.0, 1.0));
	return mix(c, a, t);
}

// Share of the leaves fallen now, for this species (0 in full leaf, 1 bare).
float season_leaf_drop(vec4 turn) {
	return max(smoothstep(turn.z, turn.w, season_look.x), season_look.y);
}

// Grass drying to straw (z), keeping its brightness; only green parts change.
vec3 season_dry(vec3 c) {
	float g = season_green(c) * season_look.z;
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 straw = vec3(0.62, 0.54, 0.34) * (lum / 0.535) * 1.05;
	return mix(c, straw, g * 0.85);
}
