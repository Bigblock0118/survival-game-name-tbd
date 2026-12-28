# Questions 100701 to 100703

Slate roofs (asked for by Block, 2026-12-28; pull request 1007, `docs/roadmap/slate-roofs.md`).

100701. **How roofing slates are made:** how much work is it to turn a slate slab into roofing slates?
     Options: (a) **split and trim**: one slab is split into four thin slates and trimmed square with a hammerstone, then laid on the rafters with no other item; (b) **split, trim and peg**: the same, but each slate is also holed and needs a wooden peg to hold it, so a roof costs pegs too and a slab gives six slates; (c) **a slater's hammer**: slates can only be split with a metal slater's hammer, so slate roofs wait for the iron age.
     Recommended: (a), which keeps building simple (Block's round-2 aim) and gives slate a use before iron.
     **Answered by Block (2026-12-28, on a card): (a) split and trim, no extras.**

100702. **What slate's weight does:** is a slate roof heavier on the frame than thatch or bark?
     Options: (a) **no difference**, the frame only has to hold a roof; (b) **heavy**, so a rafter under slate may only span about two thirds of what its timber could carry under a light roof, shown by the existing span readout and load colours; (c) **heavy and steep**, as (b), and slate also needs a pitch of 1:1 or steeper to shed water, so it will not lay at the low 1:2 pitch.
     Recommended: (b), which makes slate a choice (fireproof and lasting, but needs a stouter frame) using the load aids already built.
     **Answered by Block (2026-12-28, on a card): (a) no difference** (against the recommendation): slate lays on any frame that holds a roof.

100703. **Slate roof numbers:** how many slates per block and how well does it keep heat in?
     Four slates to a block (`per_block` 4, `reach` 1 like thatch and bark), insulation 0.25 (thatch 0.7, bark 0.35, `slate_roof` in `data/blocks.json`), one slab splits into four slates (6 + 6 hammerstone blows), each slate 0.4 kg and 128 to a stack, slate never burns (no entry in `data/fire.json`), the roof shapes are the thin bark roof shapes.
     **As built until a playtest (Block's rule, 2026-12-24).**
