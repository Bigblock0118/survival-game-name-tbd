# Questions 1190 to 1199

Raised by spreading tall grass over its block with varied heights (asked for by Block, 2026-12-20: "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1190. **How should a clump spread over its block?** Built as a first draft: each clump shape split into 3 to 5 tufts of uneven widths, drawn in to 0.7 of their lean, each set 0.05 to 0.3 m out, the layout pushed up to 0.14 m to one side, all within 0.38 m of the middle (`clump_spread` in `data/plants.json`).
      Options: (a) keep this (recommended: it draws about a fifth fewer triangles than the old clumps); (b) fewer, larger tufts, closer to the old full clumps; (c) more, thinner tufts for an even carpet, which costs a little more to draw.
1191. **How much should stand heights vary?** Built: 0.7 to 1.3 of the shape's height, in taller and shorter patches about 9 m across (`height_swing` 0.18) and each stand swung again (`height_jitter` 0.14), plus each tuft inside a clump its own height.
      Options: (a) keep (recommended); (b) less (about 0.85 to 1.15, as before but with the patches); (c) more, with tall stands up to about 1.5 times, by damp ground or in the open.
1192. **How much should clump shapes and seed heads mix?** Built: shapes still grow in patches about 26 m wide but mix block by block (`model_mix` 0.8, was 0.35), and seed heads mix at a patch's edge and inside it (`seeding_mix` 0.3).
      Options: (a) keep (recommended); (b) mix fully at random, with no patches of one shape; (c) back to clearer patches, for meadows that read as one kind of grass.
1193. **May clumps be drawn off their block's middle?** Question 461 (Kyle's choice, agreed by Block, 2026-12-18) made every clump full-size and centred on its block.
      After the first previews Block (2026-12-20) found the placement "too uniform", one clump per block reading as a grid, so this branch draws each clump up to 0.32 m off the middle, bunched toward a point in each 3 m square (`drift_m`, `drift_cell_m`, `drift_pull`, `drift_jitter_m`); clumps stay full-size, and never lean into a wall or over a drop.
      This changes part of a decision Kyle made, so it needs Kyle too.
      Options: (a) keep the drift (Block's direction, recommended: the grid is gone at no drawing cost); (b) centred again (`drift_m` 0), keeping only the uneven tufts inside each block; (c) a smaller drift, about 0.15 m.
