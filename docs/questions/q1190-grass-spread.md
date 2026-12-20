# Questions 1190 to 1199

Raised by spreading tall grass over its block with varied heights (asked for by Block, 2026-12-20: "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1190. **How should a clump spread over its block?** Built as a first draft: each clump shape split into four tufts, drawn in to 0.72 of their lean, set 0.24 m out from the middle and kept within 0.38 m of it (`clump_spread` in `data/plants.json`).
      Options: (a) keep this (recommended: the grid of tufts is gone and it draws about a fifth fewer triangles); (b) three larger tufts, closer to the old full clumps; (c) five or six thinner tufts for an even carpet, which costs a little more to draw where the tufts no longer merge cells.
1191. **How much should stand heights vary?** Built: 0.7 to 1.3 of the shape's height, in taller and shorter patches about 9 m across (`height_swing` 0.18) and each stand swung again (`height_jitter` 0.14), plus each tuft inside a clump its own height.
      Options: (a) keep (recommended); (b) less (about 0.85 to 1.15, as before but with the patches); (c) more, with tall stands up to about 1.5 times, by damp ground or in the open.
1192. **How much should clump shapes and seed heads mix?** Built: shapes still grow in patches about 26 m wide but mix block by block (`model_mix` 0.8, was 0.35), and seed heads mix at a patch's edge and inside it (`seeding_mix` 0.3).
      Options: (a) keep (recommended); (b) mix fully at random, with no patches of one shape; (c) back to clearer patches, for meadows that read as one kind of grass.
