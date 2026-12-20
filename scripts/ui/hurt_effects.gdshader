shader_type canvas_item;
// Getting hurt (HurtEffects; asked for by Kyle, 2026-12-20): a red rim that
// flashes when you take a hit and a dark red rim that beats while health is low.

uniform float flash = 0.0;   // 0..1, a hit just taken, fading
uniform float low = 0.0;     // 0..1, how strong the low-health rim is now (pulse included)

void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.6, 1.0);
	float r = length(d);
	float rim_hit = smoothstep(0.25, 0.85, r);
	float rim_low = smoothstep(0.38, 0.95, r);
	float a_hit = flash * (0.18 + 0.72 * rim_hit);
	float a_low = low * rim_low;
	vec3 hit_col = vec3(0.75, 0.04, 0.02);
	vec3 low_col = vec3(0.32, 0.0, 0.0);
	float a = clamp(a_hit + a_low, 0.0, 0.92);
	vec3 col = (hit_col * a_hit + low_col * a_low) / max(a_hit + a_low, 0.0001);
	COLOR = vec4(col, a);
}
