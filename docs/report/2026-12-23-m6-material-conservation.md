# M6 material conservation follow-up (Block, 2026-12-23)

First draft on `codex/m6-material-conservation`; not on main.

Audit findings and fixes:
- Kindling shaving read a bundle's front stick but reduced only the count of the source pile; that could change the recorded species of the remaining sticks. Consume that exact front unit with Inventory.drop_front.
- A hoist dropped the overflow of goods or recovered parts by editing only their count. Use the exact stack remainder, including mixed wood species and condition.
- Taking a two-bundle roof layer down with room for only one bundle accepted one and silently lost the other. Drop exactly the remainder at the ground below.
- Reviewed single-piece shape returns, rope bridge returns, mill and machine hopper/output collection; their current paths already return the one placed piece or keep/drop any unaccepted count. No change there.
- This is not an exhaustive item-loss audit; especially test simultaneous co-op collection and liquid transfers, full-inventory collapse/dismantle, and interrupted recipes.

Godot 4.8 `--only=smoke_bundles,smoke_hoists,smoke_roof_layers,smoke_mills,smoke_first_day`: 221 passed, 0 failed.
Earlier firewood, hoist, roof and mill run: 168 passed, 0 failed; the mixed-bundle check was moved into its own bundle test to avoid shared smoke harness edits.
New checks verify exact species remaining after kindling shaving, partial hoist recovery, and one bundle in the inventory plus one on the ground after a partial roof refund.
No recipe, yield, storage capacity, key, save or generation change.
Full smoke shards and boot/walk gate still need to be green before merge.

## Stone Age playtest handoff

Use the reviewed build with the interaction, motion and conservation changes together.
Record the commit, seed, host and guest, and each blocker or unclear hint with game hour, target, held item and inventory/free space.
Do not use the debug kit or coach the players through controls during the actual progression run.
Observe first-person actions and the other player's third-person model during repeated chopping, knapping, drilling, placing and gear changes.
Through the first night, observe whether the players can gather and organize stock, lay recipe workpieces, make and maintain a fire, and identify the cause of any survival warning.
On days two and three, work toward the existing milestone: a hafted tool, sustainable fire and enclosed shelter by night three.
Before/after conservation checks: Q drop and E recover a mixed bundle, shave one stick into kindling and scraps, return a partly accepted hoist load, remove a roof layer with one remaining stack space, and count all units in inventory plus on the ground.
Have both players attempt to collect the same placed pile, store or workpiece; check actual received item counts and that the loser of the request gets a clear refusal.
Save and rejoin with stock in a placed basket and on a pile, and compare the counts with the pre-save record.
Record first-night and third-night outcomes and any repeated unnecessary action; no milestone or balance change is implied by these checks.
Automated smoke tests exercise portions of this progression, not the uncoached human playtest.
