// The far view of a pack tree (EntityViews tiles, one quad per tree): the
// frame of the baked atlas (tools/trees/bake_impostors.gd) that faces the
// camera, the two nearest frames blended, lit by the baked model-space
// normals. The quad turns about the tree's own up axis toward the camera
// (toward the light in a shadow pass, so the shadow keeps the crown's shape).
// It fades in over fade_in by the same ramp and dither as pack_tree.gdshader,
// so the pack model and this view hand over without a swap.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float frames = 16.0;
uniform float cols = 4.0;
uniform float half_w = 4.0;
uniform float y0 = 0.0;
uniform float y1 = 12.0;
uniform float roughness_v = 0.9;
// Inside the crown the model shades itself; the far view darkens by the
// baked crown depth (normal alpha: 0 middle, 1 edge) toward inner_shade.
uniform float inner_shade = 0.6;
uniform float normal_flat = 0.5;
// Per species (textures.json impostor "shade"): evens the far view's overall
// brightness with the model's, measured side by side in the same light.
uniform float shade = 1.0;
uniform vec2 fade_in = vec2(21.0, 25.0);

varying flat float show_in;
varying flat float frame_a;
varying flat float frame_b;
varying flat float frame_t;

float ramp(vec2 r, float d) {
	return clamp((d - r.x) / max(r.y - r.x, 0.001), 0.0, 1.0);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	show_in = ramp(fade_in, distance(origin, MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
	// The camera of this pass (the light's in a shadow pass) in model space.
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec2 d = cam.xz;
	float len = length(d);
	d = len > 0.0001 ? d / len : vec2(0.0, 1.0);
	// Frame i was drawn from angle i * TAU / frames (sin = x, cos = z).
	float f = atan(d.x, d.y) / 6.28318530718 * frames;
	f = mod(f, frames);
	frame_a = floor(f);
	frame_t = f - frame_a;
	frame_b = mod(frame_a + 1.0, frames);
	vec3 right = vec3(d.y, 0.0, -d.x);
	VERTEX = right * mix(-half_w, half_w, UV.x) + vec3(0.0, mix(y1, y0, UV.y), 0.0);
	NORMAL = vec3(d.x, 0.0, d.y);
	TANGENT = right;
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

vec2 cell_uv(float fr, vec2 uv) {
	float rows = ceil(frames / cols);
	vec2 cell = vec2(mod(fr, cols), floor(fr / cols));
	return (cell + clamp(uv, vec2(0.002), vec2(0.998))) / vec2(cols, rows);
}

void fragment() {
	if (bayer4(FRAGCOORD.xy) >= show_in) {
		discard;
	}
	vec2 ua = cell_uv(frame_a, UV);
	vec2 ub = cell_uv(frame_b, UV);
	vec4 ca = texture(albedo_tex, ua);
	vec4 cb = texture(albedo_tex, ub);
	// Colour weighted by coverage, coverage the union of the two frames so
	// the crown doesn't thin out between them.
	float wa = ca.a * (1.0 - frame_t);
	float wb = cb.a * frame_t;
	float wsum = max(wa + wb, 0.0001);
	vec4 na4 = texture(normal_tex, ua);
	vec4 nb4 = texture(normal_tex, ub);
	float depth = (na4.a * wa + nb4.a * wb) / wsum;
	ALBEDO = (ca.rgb * wa + cb.rgb * wb) / wsum * mix(inner_shade, 1.0, depth) * shade;
	ALPHA = max(ca.a, cb.a);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 n = normalize((na4.rgb * wa + nb4.rgb * wb) / wsum * 2.0 - 1.0 + vec3(0.0001));
	// The baked leaf normals, part way back toward the quad's own so the
	// crown takes the light as evenly as the many-layered model does.
	NORMAL = normalize(mix(normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz), NORMAL, normal_flat));
	ROUGHNESS = roughness_v;
}
