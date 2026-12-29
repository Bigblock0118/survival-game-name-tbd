// Streaks of fine bubbles in running water (UnderwaterView): each lies along
// its own way through the water, whichever way the camera looks (Kyle,
// 2026-12-28: "when i spin the lines in teh water spin as well they should
// follow the flow of the water"). The process material's align_y turns the
// particle's Y axis to its velocity; here it only turns round that axis to
// face the camera, so looking along the current they shorten to dots.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.8, 0.9, 0.85, 0.5);
uniform float width_m = 0.011;
uniform float length_m = 0.24;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 axis = MODEL_MATRIX[1].xyz / max(size, 0.0001);
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - origin;
	vec3 side = cross(axis, to_cam);
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 wpos = origin + (side * VERTEX.x * width_m + axis * VERTEX.y * length_m) * size;
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(to_cam), 0.0)).xyz);
	// None right in front of the eye, where one would be a bar over the view.
	COLOR.a *= smoothstep(0.4, 1.0, length(to_cam));
}

void fragment() {
	ALBEDO = tint.rgb * COLOR.rgb;
	ALPHA = tint.a * COLOR.a * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y);
}
