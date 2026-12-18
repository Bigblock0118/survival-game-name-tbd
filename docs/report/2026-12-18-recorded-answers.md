# Build report: Block's recorded answers (2026-12-18)

Branch `claude/project-thread-ogicun` (asked for by Block), building answers recorded on `main` in PR 238 and question 461.

- **Question 461, tall grass gaps (Kyle's choice, agreed by Block):** every grass block that carries grass has a full-size clump centred on it (`fill_min` 1, `fill_jitter` 0), so grass meets its neighbours; patchiness comes only from bare blocks.
- **Questions 550 and 551, lightning:** more strikes seen (about 7 or 8 a game hour within 256 m at full storm), bolts drawn further out, wider far off and flickering; only 35% can start a fire, and at most one strike a game hour does.
  A strike can land up to 1.5 km out from its storm; with nothing tall to hit, it sets dry tall grass alight where no rain is falling.
- **Question 611, lids:** E with a lidded jar in hand (aiming at nothing) lifts the lid off; a lidded jar can't be drunk from, filled or poured.
- **Question 612, pickling:** vinegar poured into a placed storage jar pickles the food in it while lidded (`Pickling`).
- **Question 630, grog:** two potsherds grind into one measure of grog (0.6 kg).
- **Question 633, fireclay pieces:** a fireclay cooking pot that lasts four times as long over flames as a clay pot (clay pots now crack after about 150 game hours over flames), and fireclay bricks that lay as a brick hearth (longer embers, hotter firing, fewer cracks).
  New icons (`unfired_fireclay_pot`, `fireclay_pot`, `unfired_fireclay_brick`, `fireclay_brick`) and brick hearth textures, from `pottery_icons_voxel.py` and `fireclay_brick_tex.py` (Block's generator folder); preview `previews/fireclay-pieces/fireclay_pieces_icons_v2.png` in the project files.
- New smoke steps: `smoke_lightning_fires`, `smoke_jar_lids`, `smoke_pickling`, `smoke_grog`, `smoke_fireclay_pieces`.
- No save format change (new keys on stacks and fires default to absent).
- Questions 670 and 671 answered by Block: keep the pot wear numbers until a playtest, and one brick per hearth square until the kiln.
