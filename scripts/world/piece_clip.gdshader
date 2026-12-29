shader_type spatial;
// Building pieces drawn from Block's models (PieceModels), like their own
// "Pixel pigment" material (albedo texture, nearest filtering, roughness 0.9),
// with a per-instance cut for the joins BuildingJoins works out: a MultiMesh
// instance's custom data (x0, x1, y0, slope) keeps only the part of the model
// with x0 <= x <= x1 and y <= y0 + slope * x, in the model's own space. An
// uncut instance has (-9, 9, 99, 0).
render_mode cull_disabled;
#include "res://scripts/world/dreary.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;

varying vec3 model_v;
varying flat vec4 cut;

void vertex() {
	model_v = VERTEX;
	cut = INSTANCE_CUSTOM;
}

void fragment() {
	if (model_v.x < cut.x || model_v.x > cut.y || model_v.y > cut.z + cut.w * model_v.x) {
		discard;
	}
	ALBEDO = dreary_look(texture(albedo_tex, UV).rgb);
	ROUGHNESS = 0.9;
	SPECULAR = 0.5;
	METALLIC = 0.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
