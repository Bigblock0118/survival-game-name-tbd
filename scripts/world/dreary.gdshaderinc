// The dreary look (Block, 2026-12-28; docs/design/dreary-days.md): on an
// overcast day the world loses about half its colour and turns a little brown.
// WorldLighting sets the global: xyz the cast, w the share of colour drained;
// (1, 1, 1, 0), no change, under a clear sky. Flames, embers, blood, ripe
// food and fresh metal keep their colour (Block): what draws them doesn't
// call this, or calls dreary_keep with its material's `keep`.
global uniform vec4 dreary;

vec3 dreary_look(vec3 c) {
	return mix(c, vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), dreary.w) * dreary.xyz;
}

// keep (DrearyDays.keep_of): 0 drained, 1 kept, 0.5 kept but for its greens,
// so a bush's berries stand out and its leaves don't.
vec3 dreary_keep(vec3 c, float keep) {
	float held = keep;
	if (keep > 0.25 && keep < 0.75) {
		held = 1.0 - smoothstep(0.0, 0.12, (c.g - max(c.r, c.b)) / max(c.g, 0.001));
	}
	return mix(dreary_look(c), c, held);
}
