# Questions 1 to 15

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

1. **Chert from the ground:** answered by Block (2026-12-17): **yes, sometimes.** Each chert cell broken with a hammerstone has a chance to give a knappable nodule, and rubble otherwise.
   Built (first draft: `Salvage.quarry`, `quarried` on the item); the chance is open tuning.
2. **Weight display:** answered by Block (2026-12-17): **a load bar with the number.** The bar also shows the weight carried through `Units.mass` (kg or lb by the units setting), in line with the exact numbers Kyle chose for the other meters (question 5).
3. **Placing from the basket:** answered by Block (2026-12-17): **no, hotbar only.** Right-click places only from the hotbar (as built); more is moved to the hotbar by hand.
4. **Broken tools:** answered by Block (2026-12-17): **yes, the part that survived.** A hafted tool that breaks usually leaves its haft, or sometimes its head, to re-haft; the worn-out part is lost, and one-piece tools leave nothing.
   Built (first draft: `breaks_leave`, `Salvage.broken_tool`); the chances are open tuning.
5. **HUD precision:** answered by Kyle after the M3 playtest: **keep exact numbers.** The meters show °C, %, kcal and hours with the stage name beside each; clothes wetness now shows its % too.
   Changed on 2026-12-28 by Block, with Kyle's agreement passed on by Block (question 113001): the meters are simpler, and the exact temperature, kcal, hours awake and wet % are on the inventory screen.
6. **Start time:** answered by Kyle after the M3 playtest: **keep the 08:00 start** (about 3 °C, so an idle player shivers within the first hour).
7. **Death penalty:** answered by Kyle after the M3 playtest: **keep it for now** (respawn with 80% water, 1500 kcal and nutrients at 40, items left where you died).
   Revisit after the M6 playtest if needed.
8. **Field guide unlocks:** answered by Block (2026-12-17): **every page from the start** (as built), so the guide works as a full manual.
9. **Fur treatment:** answered by Block (2026-12-16): wax and oils come from **rendered fat** and **beeswax**, both built in M4.1 (rendering fat with butchery; beeswax from wild bees).
10. **Beams and roofs:** answered by Block (2026-12-16): **cells on the grid,** as block shapes, with one saved record per beam (see "Beams and roofs on the grid" under M5).
11. **Roof angles and peaks:** answered by Block (2026-12-16): **three pitches, 1:2, 1:1 and 2:1** (about 27°, 45° and 63°), with gable, hip and lean-to peaks (see "Beams and roofs on the grid" under M5).
12. **Underground supports:** answered by Block (2026-12-16): **beams floor to ceiling on at least two sides with a cross-beam touching the ceiling, holding 2–8 blocks forward and back and 1–4 to either side by wood species, quality and condition** (see "Mining and cave-ins" under M8).
13. **Block data:** answered by Block (2026-12-16): **16-bit block states from `data/blocks.json`, per-chunk palettes over the existing 1-byte arrays, and a sparse per-block data layer,** saved by name (see "Block storage that can grow" under "Code structure").
    It lands before chunk streaming and M5.
14. **Thin pieces:** answered by Block (2026-12-16): **thin shapes on the grid,** not entities: bark sheets and bedding as `floor_cover`, wattle and bark walls as `panel`, stake and withy fences as `fence` (see "Block storage that can grow" under "Code structure").
15. **Torches:** what they are made from: answered by Block (2026-12-17): **three kinds, weak to strong:** a rolled birch bark torch (quick to make, short), a stick wrapped in bark or fibre with spruce pitch (medium), and fibre soaked in tallow (longest).
    Great mullein and the dipped stalk torch are on main (`smoke_m5_mullein.gd`).
    How long a torch burns: answered by Block (2026-12-17): **generous, 1 to 3 game hours** by kind, so one or two torches last most of a night (exact numbers are tuning).
    What puts it out: answered by Block (2026-12-17): **going under water, rain once weather exists, and the player can snuff it** to save what is left and relight it at a fire.
    Built on `claude/m5-lighting` (M5 PR 6; see "Lighting" under M5), except the mullein torch and rain.
