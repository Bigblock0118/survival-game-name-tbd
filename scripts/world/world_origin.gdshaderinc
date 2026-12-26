// The floating origin (WorldOrigin, docs/design/world-origin.md): what is
// drawn is shifted by minus world_origin so the camera stays near 0. A shader
// that needs where something is in the world adds it back; the origin is
// always a whole multiple of 512 m and moves only in x and z, so a texture
// that repeats every metre reads the same from the shifted position, and
// MODEL_MATRIX[3] (or a vertex's position) plus world_origin is the same
// float as before the shift.
#ifndef WORLD_ORIGIN_INC
#define WORLD_ORIGIN_INC
global uniform vec3 world_origin;
#endif
