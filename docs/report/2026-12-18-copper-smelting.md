# Copper smelting, casting and cold-hammering (2026-12-18)

Asked for by Block (2026-12-18, "keep moving forward with copper processing"), on branch `claude/project-thread-al5pth`, stacked on mining and crushing (PR 233). Built on his recorded copper tool order (question 289) and four new answers (questions 650 to 653).

What the player sees:
- Cold-hammering: a native copper nugget laid on a stone and hammered with a hammerstone becomes an awl, two fishhooks, three beads, or (from two nuggets) a small blade. Annealing steps heat it in a fire beside the work; without a fire the copper keeps hardening, and too many blows make it brittle.
- A copper hook and line (cordage and a copper fishhook) is a water trap that catches half again as much as a gorge.
- Smelting: a fired crucible beds down in a fire; malachite grains, picked ore or native copper right-clicked onto the fire charge it. Wood never melts it; a fire mostly of charcoal does in a few game hours, and leather bellows in well under two. Crushed ore is refused until washed. Inspecting the fire shows the crucible's glow (dull red to yellow-white).
- A crucible may crack the first time it reaches melting heat in a firing, soft-fired ones far more often (Block, question 632), losing what it held.
- Casting: moulds for a flat axe, chisel, knife blade and flat hoe blade, pecked into a sandstone slab or shaped in clay and pit-fired. Holding a mould and right-clicking the fire pours a soft casting; its quality sits between the copper's and the mould's. Stone moulds wear slowly; clay ones sometimes crack.
- The castings are hammered hard at the edge, ground and hafted into a copper flat axe, chisel, knife and hoe, each re-edged by hammering.
- "Charcoal clamp" is now "charcoal mound" everywhere the player reads it (Block, 2026-12-18).
- Voxel box models in the hand and on the ground, and icons from the same boxes, for the 22 new items; field guide pages "Hammering native copper" and "Smelting and casting copper", each with a picture.

How it works: see `docs/design/copper-working.md`.
No save version change: new keys on fire entities and stacks, and copper's material category moved from bulk to metal (old native copper stacks carry no parts).

Tested: `tests/smoke_cold_work.gd` and `tests/smoke_smelting.gd` (steps `smoke_cold_work`, `smoke_smelting`, 139 checks), the full smoke test and the boot test.

Left: the copper pick, adze and copper-jawed tongs (step 3 of the tool order), a simple furnace with fireclay lining and tuyeres, slag; open questions 654 to 658 (and 630 and 633 from the crucible).
Question 631 (Block): a 2.5 kg crucible, 0.5 kg tool moulds, copper in 0.5 kg lots.
