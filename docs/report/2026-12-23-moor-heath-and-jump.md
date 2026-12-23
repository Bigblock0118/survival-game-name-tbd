# Moor fixes from Kyle's first look on his graphics card (2026-12-23)

Two things Kyle reported from the moor on his PC, both fixed here.

- **Green in the middle of the dirt on heath slopes.** The generator filled the soil under a heath top with heath, where grass has dirt under it.
  A heath block draws its green edge at the top of its sides, so every block down a step showed the edge again: green, dirt, green, dirt.
  The soil under heath is now dirt, so only the top block has the green edge.
  The picture files and the block data were right and are unchanged.
  This changes generated blocks, so the save version is 67 (64, 65 and 66 are held by other open pull requests) and the generation fingerprint is written again.
- **The game froze on the F6 jump to the moor.** The jump moved the player about 2.6 km into land not made yet, and the next frames made and drew all of it at once: here about 8 s in the chunk meshes and then 42 s in the region check, in single frames.
  The jump (and the jump to the sea shore, which did the same) now opens the loading screen, makes the regions and draws the ground and things behind it, then fades in.
  Measured headless here after the fix: the wait is on the loading screen, and the worst frame after it is 0.2 s.

Checks: `smoke_moor` has a new check that heath lies on dirt and never on heath.
The jump is a debug button on the F6 panel and has no check of its own in the suite; it was timed with a throwaway script.
