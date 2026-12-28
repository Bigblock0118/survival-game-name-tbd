// Thick and thin trunks (TreeGirth): a tree model's trunk axis (centre x, z
// and radius) and heights, and each drawing's step. One mesh per model serves
// every step (the video memory pass, 2026-12-21).
uniform vec3 girth_axis = vec3(0.0);
uniform vec2 girth_y = vec2(0.0);
instance uniform float girth_k = 1.0;

// TreeGirth.push(): the bark moves out by (k - 1) r, points further out
// less, none past 3.5 r, nothing above girth_y.y. Change both together.
vec3 girth_push(vec3 v) {
	float r = girth_axis.z;
	if (girth_k == 1.0 || r <= 0.0 || v.y >= girth_y.y) {
		return v;
	}
	vec2 off = v.xz - girth_axis.xy;
	float d = length(off);
	if (d < 0.0001 || d > r * 3.5) {
		return v;
	}
	float w = (1.0 - smoothstep(girth_y.x, girth_y.y, v.y)) * (1.0 - smoothstep(r * 1.5, r * 3.5, d)) * min(1.0, d / r);
	vec2 p = v.xz + off / d * (girth_k - 1.0) * r * w;
	return vec3(p.x, v.y, p.y);
}
