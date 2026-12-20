# Pulling wild plants up by the roots (2026-12-20)

Asked for by Kyle: picked mullein left a root that couldn't be broken, and the other plants should work the same way.

- No wild plant could ever be removed: a picked patch stayed as a stub until it regrew, and it blocked tilling ("Something is growing or standing there").
- New helper `Uprooting` (`scripts/gameplay/uprooting.gd`), called from `GameAuthority._swing_entity` (no new `request_*`, so co-op clients use it through `request_swing`).
- Hold the left mouse button on a wild plant: nettle, ramps, dandelion, wild einkorn and barley, mullein, yarrow, plantain, reeds, rushes and sphagnum come up by hand (1 to 3 pulls); cattail rhizomes and cut hazel or willow stools need a digging stick and are dug or cut first as before.
- The plant is removed for good (a generated one stays removed in the save, like a felled tree); what was still on it comes up into the pack, the rest dropped where it grew.
- Numbers in `data/plants.json` (`uproot` section and per-species `uproot`), validated by `GameData`.
- The HUD box under the crosshair shows "Hold LMB: Pull it up, roots and all (n/N)"; field guide "Wild plants" page says how.
- Tests: new step `smoke_uproot`; the cattail step's last check now uses E for "grows back", since LMB with the digging stick now grubs the dug stand out (changed on purpose).
- No save format change.
