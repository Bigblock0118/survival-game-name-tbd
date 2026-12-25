// The entity textures (BlockTextures' entity array: bark, foliage, plant
// sprites, animal coats, surfaces) come in pages of ENTITY_PAGE layers, one
// Texture2DArray each, since Direct3D 12 crashes on a texture of more than
// 4096 layers x mip levels (BlockTextures.MAX_SUBRESOURCES): 512 layers of
// 64 px art with their 7 mip levels are 3,584. A layer number is the same as
// it would be in one array; ent_tex and ent_tex_grad find its page, so a
// shader reads every page through them instead of texture(textures, ...).
// The page is chosen by the layer, which is the same over a whole draw or
// instance, so the branch never splits a pixel quad and the mip level is the
// one a single array gave. BlockTextures.bind_entity_pages sets the uniforms.
// ENTITY_PAGE must match BlockTextures.ENTITY_PAGE_LAYERS and the number of
// textures_N uniforms BlockTextures.ENTITY_PAGES (the smoke test checks both).
// A shader that wants other filtering defines ENTITY_FILTER first.
#ifndef ENTITY_FILTER
#define ENTITY_FILTER filter_linear_mipmap_anisotropic
#endif
#define ENTITY_PAGE 512.0

uniform sampler2DArray textures : source_color, ENTITY_FILTER, repeat_enable;
uniform sampler2DArray textures_2 : source_color, ENTITY_FILTER, repeat_enable;
uniform sampler2DArray textures_3 : source_color, ENTITY_FILTER, repeat_enable;

// texture(textures, uvl) for a layer on any page (uvl.z the layer).
vec4 ent_tex(vec3 uvl) {
	if (uvl.z < ENTITY_PAGE) {
		return texture(textures, uvl);
	} else if (uvl.z < 2.0 * ENTITY_PAGE) {
		return texture(textures_2, vec3(uvl.xy, uvl.z - ENTITY_PAGE));
	}
	return texture(textures_3, vec3(uvl.xy, uvl.z - 2.0 * ENTITY_PAGE));
}

// textureGrad(textures, uvl, dx, dy) for a layer on any page.
vec4 ent_tex_grad(vec3 uvl, vec2 dx, vec2 dy) {
	if (uvl.z < ENTITY_PAGE) {
		return textureGrad(textures, uvl, dx, dy);
	} else if (uvl.z < 2.0 * ENTITY_PAGE) {
		return textureGrad(textures_2, vec3(uvl.xy, uvl.z - ENTITY_PAGE), dx, dy);
	}
	return textureGrad(textures_3, vec3(uvl.xy, uvl.z - 2.0 * ENTITY_PAGE), dx, dy);
}
