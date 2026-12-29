// Fallen logs and stumps (EntityViews._spawn_node): bark wrapped round the
// sides, 1 m per tile like standing trunks, and end grain on the cut faces.
// Both are layers of BlockTextures' array; a layer below 0 keeps the flat
// albedo colour. The mesh is a CylinderMesh in metres, centred on the origin.
shader_type spatial;

#include "res://scripts/entities/entity_pages.gdshaderinc"
#include "res://scripts/world/dreary.gdshaderinc"
uniform float bark_layer = -1.0;
uniform float end_layer = -1.0;
// Every log and stump of a species shares one material (EntityViews._wood_material),
// so the sizes of each one come from its own CylinderMesh, not from uniforms:
// instance uniforms ran out (the global buffer holds about 4,096 instances,
// and a world has thousands of logs), and the logs past that drew their bark
// at a different scale each time they were rebuilt (Kyle, 2026-12-20).
uniform vec3 flat_colour : source_color = vec3(0.4, 0.3, 0.2);
// LogBatches draws many logs as one MultiMesh of a unit cylinder (top radius
// 0.85, bottom 1, height 1, the same rings and segments as a log's own mesh);
// there `batched` is 1 and each instance carries what its own mesh and
// material carry otherwise: INSTANCE_CUSTOM = (radius, length, bark layer,
// end layer), COLOR = the flat colour (linear). The instance's
// transform is only the log's turn and place; the size is applied here, with
// the normals corrected for it, since the engine only does that for the
// node's own scale and not for each instance's.
uniform float batched = 0.0;

varying vec3 obj;
varying float cap;
varying vec2 cap_uv;   // across a cut face, 0..1 from rim to rim
varying float mid_radius;   // the side's radius halfway up
varying flat float bark_l;
varying flat float end_l;
varying flat vec3 flat_c;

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
	bark_l = bark_layer;
	end_l = end_layer;
	flat_c = flat_colour;
	if (batched > 0.5) {
		vec3 size = vec3(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.x);
		mid_radius *= size.x;
		VERTEX *= size;
		NORMAL = normalize(NORMAL / size);
		obj = VERTEX;
		bark_l = INSTANCE_CUSTOM.z;
		end_l = INSTANCE_CUSTOM.w;
		flat_c = COLOR.rgb;
	}
}

void fragment() {
	float layer = cap > 0.5 ? end_l : bark_l;
	if (layer < 0.0) {
		ALBEDO = flat_c;
	} else if (cap > 0.5) {
		ALBEDO = ent_tex(vec3(cap_uv, layer)).rgb;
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
		ALBEDO = ent_tex_grad(vec3(uv, layer), dx, dy).rgb;
	}
	ALBEDO = dreary_look(ALBEDO);
	ROUGHNESS = 1.0;
}
