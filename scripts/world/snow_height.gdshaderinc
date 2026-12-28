// The snow lying at a height (cm), for the raised snow layer, the trails
// pressed into it and the tall grass it buries: SnowView hands each material
// the depth at every height level (Snow.levels) with the cooling per metre.
uniform float snow_levels[8];
uniform float cool_from_m = 50.0;
uniform float cool_per_m = 0.075;
uniform float cool_max_c = 14.0;
uniform float level_c = 2.0;

float by_height(float lv0, float lv1, float lv2, float lv3, float lv4, float lv5, float lv6, float lv7, float y) {
	float lv = clamp(clamp((y - cool_from_m) * cool_per_m, 0.0, cool_max_c) / level_c, 0.0, 7.0);
	float a = lv0; float b = lv1; float f = lv;
	if (lv >= 6.0) { a = lv6; b = lv7; f = lv - 6.0; }
	else if (lv >= 5.0) { a = lv5; b = lv6; f = lv - 5.0; }
	else if (lv >= 4.0) { a = lv4; b = lv5; f = lv - 4.0; }
	else if (lv >= 3.0) { a = lv3; b = lv4; f = lv - 3.0; }
	else if (lv >= 2.0) { a = lv2; b = lv3; f = lv - 2.0; }
	else if (lv >= 1.0) { a = lv1; b = lv2; f = lv - 1.0; }
	return mix(a, b, f);
}

float snow_cm_at(float y) {
	return by_height(snow_levels[0], snow_levels[1], snow_levels[2], snow_levels[3],
		snow_levels[4], snow_levels[5], snow_levels[6], snow_levels[7], y);
}
