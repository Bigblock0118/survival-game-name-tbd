# Chalk flint made natural (2026-12-28)

Block, playing test build 6: the flint in the chalk "looks unnatural and too much like a domino".
- **Cause:** a flint block showed three rows of identical black ovals on a white face, and the generator laid the blocks in dead-level rows of 4 m patches.
- **Texture:** the flint is one wandering seam of lumpy pieces of different sizes, with a pale rind, a glassy core and a few loose pieces above and below. There are four side looks and two top looks, picked per block by position (`data/textures/chalk.json`, `tools/ground/chalk_textures.py`).
- **Layout:** `Geology.chalk_rock` shifts a band up or down by up to 1.6 blocks (`CHALK_FLINT_WAVE`) along a face, and roughens a patch's edge with a 2 m hash on top of the 4 m one. A column still has a band in one slot of every 6, so bands stay one block thick with chalk between.
- **Look:** Block looked at a before and after picture made from the game's own band placement and the real textures ("that looks alot better", 2026-12-28).
- **Save version:** this changes what the seed generates, so it takes the next save version and writes `tests/golden/generation.txt` again.
