# Questions 102301 to 102304: rebalancing copper, iron and clay (pull request 1023)

Raised by Block's playtest remark of 2026-12-28: "Copper is too rare, iron is too easy to find and clay is too common."
Plan: `docs/roadmap/iron-ore-and-slate.md` ("Rebalancing copper, iron and clay").
All four are tuning numbers: the mechanics are decided and only how much is open.
Measured on the first map of the test seed (1,024 m square, a column every 4 m, ore counted when it lies within 6 blocks under the soil, the panning depth) before and after.

102301. **How much copper ore?**
        As built: `Geology.ORE_FAULT_CHANCE` 0.22 to 0.35 (per block of sandstone or shale on a fault plane) and `Geology.ORE_CONTACT_CHANCE` 0.04 to 0.12 (per block at the sandstone-shale contact).
        Columns with copper ore in reach 2.3% to 6.0% of the land; copper lumps lying on the ground 32 to 84 on the map; the nearest lump from a random spot 101 m to 71 m (middle), 191 m to 147 m (nine times in ten).
        Why: Block found copper too rare; the first copper age is where the player first needs to go looking.
        **As built until a playtest (Block's rule, 2026-12-24).**

102302. **How much iron ore?**
        As built: `Geology.IRON_PATCH` -0.1 to 0.5 (the ironstone bed lies under about an eighth of the land instead of over half) and `Geology.IRON_THICK` 0.35 to 0.62 (fewer two-block-thick places); the fens' bog iron patches (`Fens.IRON_FROM`, question 99501) -0.05 to 0.2; ground lumps are kept with a share per ore (`markers.ore_keep` in `data/discovery.json`): copper 1.0, hematite 0.3, limonite 0.4.
        Later the same day Block chose that iron needs bronze (question 107101), so iron ore leaves no lumps on the ground at all and only copper's share is left in `ore_keep`.
        Columns with iron ore in reach 13.0% to 2.4% of the land; iron lumps lying on the ground 195 to 17 on the map; the nearest hematite lump from a random spot 53 m to 219 m (middle).
        In the slate belt (Block's check sheet, test build 6: "iron is way to common"): ore within 2 blocks of the ground 6.3% to 1.2% of the belt; from a point in the belt the nearest such ore 28 m to 62 m away (middle), the nearest iron lump 49 m to 165 m.
        Why: Block found iron too easy to find; it should be a trip, not a stroll, and rarer than copper on the ground.
        **As built until a playtest (Block's rule, 2026-12-24).**

102303. **How much clay on the ground?**
        As built: a bank within 6 m of water is clay where the clay noise is over `WorldGenerator.CLAY_BANK_FROM` 0.25 (was -0.25, about three quarters of such banks, now about a fifth), a still pond's bed where it is over `CLAY_POND_FROM` 0.3 (was -0.1); the rest of a bank is grass or soil as before, and a pond's bed sand.
        Surface clay 2.5% to 1.2% of the land on the first map.
        Why: Block found clay too common; it still lies by every stream and pond, in patches.
        **As built until a playtest (Block's rule, 2026-12-24).**

102304. **How much clay in caves?**
        As built: `clay_share` in `data/caves.json` 0.3 to 0.15, the share of a cave's floor that is clay.
        Why: the same complaint; caves were a second easy source of clay.
        **As built until a playtest (Block's rule, 2026-12-24).**
