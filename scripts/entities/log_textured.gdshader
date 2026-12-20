// Fallen logs and stumps (EntityViews._spawn_node): bark wrapped round the
// sides, 1 m per tile like standing trunks, and end grain on the cut faces.
// Both are layers of BlockTextures' array; a layer below 0 keeps the flat
// albedo colour. The mesh is a CylinderMesh in metres, centred on the origin.
shader_type spatial;

uniform sampler2DArray textures : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bark_layer = -1.0;
uniform float end_layer = -1.0;
// Per log or stump (EntityViews._wood_material): instance uniforms, so
// every log of a species shares one material.
instance uniform float top_radius = 0.2;
instance uniform float bottom_radius = 0.2;
uniform vec3 flat_colour : source_color = vec3(0.4, 0.3, 0.2);

varying vec3 obj;
varying float cap;

void vertex() {
	obj = VERTEX;
	cap = abs(NORMAL.y) > 0.7 ? 1.0 : 0.0;
}

void fragment() {
	float layer = cap > 0.5 ? end_layer : bark_layer;
	if (layer < 0.0) {
		ALBEDO = flat_colour;
	} else if (cap > 0.5) {
		float r = obj.y > 0.0 ? top_radius : bottom_radius;
		vec2 uv = obj.xz / (2.0 * r) + 0.5;
		ALBEDO = texture(textures, vec3(uv, layer)).rgb;
	} else {
		float r = mix(bottom_radius, top_radius, 0.5);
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
