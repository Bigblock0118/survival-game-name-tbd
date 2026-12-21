# Questions 1140 to 1149

Raised by the early building materials (asked for by Block, 2026-12-20; design in `docs/design/early-building.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1140. **How many boughs:** built as 3 boughs a block of roof, 6 within reach on a tree (one grows back every 12 game days) and 4 on a felled log.
      Options: (a) **keep these** (recommended: a lean-to roof of 3 blocks takes about one and a half trees); (b) more per tree, so one tree roofs a lean-to; (c) fewer, so boughs stay a stopgap.
     **Answered by Block (2026-12-21): (a), keep the bough amounts.**
1141. **Boughs drying out:** a bough roof never sheds its needles or wears out.
      Options: (a) **wait for roof weathering** (recommended: grass thatch already waits on it); (b) bough roofs and brush walls lose insulation as they dry over a few weeks now.
     **Answered by Block (2026-12-21): (a), wait for roof weathering, which will cover boughs and thatch together.**
1142. **Brush wall warmth:** built at insulation 0.25 (bare wattle 0.2, a bough roof 0.3).
      Options: (a) **keep** (recommended: a windbreak, not a wall); (b) raise it toward daubed wattle.
     **Answered by Block (2026-12-21): (a), keep brush wall insulation at 0.25.**
1143. **What a pole upright carries:** built to carry anything a wooden post carries.
      Options: (a) **only light roofs** (boughs, thatch, bark) and walls, not beams of hewn timber or sod roofs (recommended: realistic for a thin pole); (b) keep it like a post.
     **Answered by Block (2026-12-21): (a), a pole upright carries only light roofs (boughs, thatch, bark) and walls, not hewn beams or sod roofs.** Built on branch `claude/project-thread-ei7t0d`: `light_only` on `pole_post` in `data/blocks.json`; a hewn beam won't rest on one and sod won't go on a roof run that does (question 1402).
1144. **What tamps (answered by Block, 2026-12-21: keep what tamps now, and add a purpose-built rammer):** a pole (4 swings a cell of loose dirt), raw timber, a wooden post or a wall log; loose dirt and loose clay become packed earth, gravel a gravel path; sand doesn't tamp.
      The rammer is built (option b): see `docs/questions/q1360-tamping-rammer.md`.
      Option (c), damp sand tamping, is not chosen.
1145. **Chinking dry stone:** a dry stone cell keeps insulation 0.4 and can't be chinked.
      Options: (a) **moss or clay pressed into it** raises it like a chinked log wall (recommended); (b) leave dry stone as it is.
     **Answered by Block (2026-12-21): (a), moss or clay pressed into dry stone raises its insulation like a chinked log wall.** Built on branch `claude/project-thread-ei7t0d`: 1 sphagnum or 1 daub right-clicked onto a dry stone cell makes chinked dry stone (`chinked_dry_stone_<rock>`, insulation 0.65), with its own textures (question 1403).
1146. **Daub drying:** daub works at once, with no drying time, and rain doesn't wash it.
      Options: (a) **keep it simple for now** (recommended); (b) fresh daub dries over a day and is weaker until then; (c) rain on an unroofed daubed wall slowly wears it back to wattle.
     **Answered by Block (2026-12-21): (a), keep daub simple: works at once, rain doesn't wash it.**
1147. **Log wall amounts:** 1 wall log (hewn from 1 raw timber) a block; chinking takes 2 sphagnum or 1 daub.
      Options: (a) **keep** (recommended); (b) 2 wall logs a block, closer to real log sizes.
     **Answered by Block (2026-12-21): (a), keep 1 wall log a block.**
1148. **Cob:** 2 clay, 2 sand and 2 chopped grass make 4 cells, which stand at once and keep heat in at 0.6.
      Options: (a) **keep** (recommended); (b) cob slumps until it dries over a day or two, so walls go up a lift at a time.
     **Answered by Block (2026-12-21): (a), keep cob standing at once.**
1149. **Gravel paths and obsidian:** a gravel path walks like a packed trail (12% quicker than open ground) and never wears; obsidian fragments fit as dry stone like other rubble.
      Options: (a) **keep both** (recommended); (b) gravel paths quicker than trails; (c) obsidian dry stone cuts bare hands that collect it.
     **Answered by Block (2026-12-21): (a), keep both gravel paths and obsidian dry stone as built.**
