// Falling rain (WeatherView): each particle is a thin streak along its own
// velocity (the process material's align_y turns the particle's Y axis to
// it, so wind slants the rain), turned round that axis to face the camera.
// Brighter in the middle and fading at both ends; `light` dims it at night.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.82, 0.86, 0.92, 0.6);
uniform float light = 1.0;
uniform float width_m = 0.02;
uniform float length_m = 0.6;
uniform float near_m = 0.0;   // faded out closer than this (driven snow, BlizzardSnow)

varying flat float near_fade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - origin;
	vec3 side = cross(axis, to_cam);
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 wpos = origin + side * VERTEX.x * width_m + axis * VERTEX.y * length_m;
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	near_fade = near_m > 0.0 ? smoothstep(near_m, near_m * 2.5, length(to_cam)) : 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(to_cam), 0.0)).xyz);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.55, UV.y);
	ALBEDO = tint.rgb * light;
	ALPHA = tint.a * across * along * near_fade;
}
