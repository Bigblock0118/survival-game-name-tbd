# Questions 18 to 20

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the texture work:

18. **Texture filtering:** answered by Block (2026-12-17): **smooth** (linear with mipmaps, as built), following "not pure pixel art" in Block's style guide.
19. **Shader files:** answered by Block and Kyle (2026-12-17; Kyle's agreement passed on by Block): **`.gdshader` files are allowed** under the "pure GDScript" rule, as part of the project like scenes.
    They are Godot's own shading language, not a plugin, module or extension; the game has six (blocks, water, fire flame, trees and plants, logs, built pieces).
    `CLAUDE.md` and `CONVENTIONS.md` say so.
20. **Where texture data lives:** answered by Block (2026-12-17): **keep `data/textures.json` separate** (as built): `data/blocks.json` says what a block is and `data/textures.json` what it looks like, alongside the art for items, plants and creatures.
