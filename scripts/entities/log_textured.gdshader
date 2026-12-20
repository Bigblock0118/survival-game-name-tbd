// Fallen logs and stumps (EntityViews._spawn_node): bark wrapped round the
// sides, 1 m per tile like standing trunks, and end grain on the cut faces.
// Both are layers of BlockTextures' array; a layer below 0 keeps the flat
// albedo colour. The mesh is a CylinderMesh in metres, centred on the origin.
shader_type spatial;

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bark_layer = -1.0;
uniform float end_layer = -1.0;
// Every log and stump of a species shares one material (EntityViews._wood_material),
// so the sizes of each one come from its own CylinderMesh, not from uniforms:
// instance uniforms ran out (the global buffer holds about 4,096 instances,
// and a world has thousands of logs), and the logs past that drew their bark
// at a different scale each time they were rebuilt (Kyle, 2026-12-20).
uniform vec3 flat_colour : source_color = vec3(0.4, 0.3, 0.2);

varying vec3 obj;
varying float cap;
varying vec2 cap_uv;   // across a cut face, 0..1 from rim to rim
varying float mid_radius;   // the side's radius halfway up

void vertex() {
	obj = VERTEX;
	cap = abs(NORMAL.y) > 0.7 ? 1.0 : 0.0;
	// CylinderMesh maps the top cap's disc into the UV square centred on
	// (0.25, 0.75) and the bottom cap's into the one on (0.75, 0.75), mirrored
	// in v; scaled up here to the whole disc.
	cap_uv = NORMAL.y > 0.0 ? (UV - vec2(0.25, 0.75)) * 2.0 + 0.5
		: vec2(UV.x - 0.75, 0.75 - UV.y) * 2.0 + 0.5;
	// On the sides the normal's slope is (bottom - top radius) / height, so
	// every side vertex gives the same radius at mid-height.
	float slope = NORMAL.y / max(length(NORMAL.xz), 1e-4);
	mid_radius = length(VERTEX.xz) + slope * VERTEX.y;
}

void fragment() {
	float layer = cap > 0.5 ? end_layer : bark_layer;
	if (layer < 0.0) {
		ALBEDO = flat_colour;
	} else if (cap > 0.5) {
		ALBEDO = texture(textures, vec3(cap_uv, layer)).rgb;
	} else {
		float r = mid_radius;
		float tiles = max(1.0, round(6.2832 * r));
		float a = atan(obj.z, obj.x) / 6.2832;
		// Mip level from the seam-free half of the circle, so the wrap seam
		// doesn't show as a line.
		float a2 = fract(a + 0.5);
		vec2 uv = vec2(a * tiles, -obj.y);
		vec2 uv2 = vec2(a2 * tiles, -obj.y);
		vec2 dx = abs(dFdx(uv.x)) < abs(dFdx(uv2.x)) ? dFdx(uv) : dFdx(uv2);
		vec2 dy = abs(dFdy(uv.x)) < abs(dFdy(uv2.x)) ? dFdy(uv) : dFdy(uv2);
		ALBEDO = textureGrad(textures, vec3(uv, layer), dx, dy).rgb;
	}
	ROUGHNESS = 1.0;
}
