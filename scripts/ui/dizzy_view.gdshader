shader_type canvas_item;
// Dizzy from fly agaric (DizzyView; Block, question 2027: the view sways and
// blurs a little while it lasts). Drawn over the world, under the HUD: the
// picture is softened by a small blur and a faint second image that drifts
// round the first. Look only: game state never reads it.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.0;   // 0..1, how dizzy now
uniform vec2 drift = vec2(0.0);   // where the second image sits, in screen shares

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE * (1.0 + 3.0 * amount);
	vec3 c = texture(screen_tex, uv).rgb * 0.36;
	c += texture(screen_tex, uv + vec2(px.x, 0.0)).rgb * 0.16;
	c += texture(screen_tex, uv - vec2(px.x, 0.0)).rgb * 0.16;
	c += texture(screen_tex, uv + vec2(0.0, px.y)).rgb * 0.16;
	c += texture(screen_tex, uv - vec2(0.0, px.y)).rgb * 0.16;
	vec3 ghost = texture(screen_tex, clamp(uv + drift * amount, vec2(0.0), vec2(1.0))).rgb;
	c = mix(c, ghost, 0.3 * amount);
	// a little darker toward the edges, as when the head swims
	vec2 d = (UV - vec2(0.5)) * vec2(1.6, 1.0);
	c *= 1.0 - 0.25 * amount * smoothstep(0.3, 0.95, length(d));
	COLOR = vec4(c, 1.0);
}
