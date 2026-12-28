# Questions 81900 to 81999: entity texture pages

Raised by pull request 819 (entity textures in pages of 512 layers, so every open pull request merged stays under Direct3D 12's limit; asked for by Kyle through Block, 2026-12-24; `docs/design/textures-and-models.md`, `docs/roadmap/hardware-targets.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

81900. **Should every system share one set of entity texture pages on the graphics card?**
       Found, not changed: `EntityViews`, `AnimalModels`, `PlayerModel` and each player's `Feedback` (held parts) each build their own copy of the entity textures (`BlockTextures.entity_texture_pages`), so the same pictures sit on the graphics card four times.
       Each copy of today's 500 layers is about 11 MB (64 x 64 x 4 bytes a layer, a third more for mip levels), so about 33 MB is spent on copies; with every open pull request's art merged (643 layers) about 42 MB.
       The copies were kept separate so no graphics resource outlives the renderer at exit (`texture_array`'s note).
       Options:
       (a) Share one set, built once by `BlockTextures` for the session and dropped by `tests/exit_cleanup.gd` with the rest (recommended: the pictures are identical, and it cuts video memory on 6 GB cards).
       (b) Leave the copies as they are.
       **Answered by Block (2026-12-27, on a card): (a), share one set.** First draft on main (pull request 1122).
