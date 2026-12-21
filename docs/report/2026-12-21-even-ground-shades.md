# Ground blocks drawn at one shade (2026-12-21)

Asked for by Kyle (2026-12-21): open grass and dirt showed blocks of slightly different shades, and he doesn't like it.
Branch `claude/project-thread-z466ij`.

## Cause

`ChunkMesher._col` multiplied every face's vertex colour by a random per-block brightness tint (`_tint`, 0.93 to 1.05; per 0.5 m cell on subdivided blocks).
On flat textured ground that showed as a patchwork of light and dark squares.
The texture variants themselves have the same average colour (grass tops, dirt and the path wears all within 1%).

## What changed

- A textured face's vertex colour is now its face shade only; untextured faces (flat material colour) keep the tint.
- Variety on the ground comes from the texture's look variants, as `docs/texture_style.md` intends (variants only rearrange detail).
- No save change; chunks remesh with the new look.

## Tests

- Smoke `test_textures`: every open grass top in the sampled chunks has one shade.
