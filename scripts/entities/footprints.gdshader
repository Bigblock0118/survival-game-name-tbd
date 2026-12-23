shader_type spatial;
// Footprints and animal tracks (FootprintViews): one flat square a print, its
// drawing picked from the 4 by 3 atlas by INSTANCE_CUSTOM.x, its colour the
// ground's (snow, mud, sand) and COLOR.a how clear it still is. The atlas is
// grey: dark is the pressed bottom, light the rim pushed up round it.
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

uniform sampler2D atlas : filter_nearest_mipmap, repeat_disable;

varying flat float cell;

void vertex() {
	cell = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 at = vec2(mod(cell, 4.0), floor(cell / 4.0));
	vec4 t = texture(atlas, (at + clamp(UV, 0.01, 0.99)) / vec2(4.0, 3.0));
	ALBEDO = COLOR.rgb * mix(0.7, 1.7, t.r);
	ALPHA = t.a * COLOR.a * mix(0.85, 0.45, t.r);
	ROUGHNESS = 1.0;
}
