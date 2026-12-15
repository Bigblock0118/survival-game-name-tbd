# Milestone 2: Gathering, Crafting Framework, Tool Stages

**Engine:** Godot 4.8 stable, GDScript only. Older reports are in `docs/` (M1.2 is `docs/REPORT_M1_2.md`).
**Tests:**
- Smoke test **260 / 260 pass** (172 before M2; 56 new checks for gathering, crafting and curing, 10 in patch 2.1, 22 in patch 2.2).
- The boot test drives the real scene with real key presses: empty start, the F6 debug menu and test kit, laying a stick down, the craft panel, the HUD prompts, the field guide, save/load and the benchmark.

**Saves:** the save format is now version 4. Older saves are refused; start a new game.

## Patch 2.2: clearer HUD and a field guide

| You asked | What changed |
|---|---|
| Make the HUD more intuitive | The box under the crosshair lists what you can do with the thing you're looking at, one row per key: a gold key badge (**E**, **Hold LMB**, **Hold E**, **RMB**) and what it does. Actions you can't do yet stay in the list, greyed out, and say what's missing, for example "Felling needs an axe (stone hand axe or hafted stone axe)" or "Peeling bark needs a sharp flake". The RMB row says whether the stock you hold can be laid down there, and if not, why. Under the hotbar, the held item's name now stays visible, with a line on how to use it: "Hold LMB on soil to loosen it", "Craft stock: right-click it onto a surface, then E on it". |
| A crafting recipe guide, so crafting and progression aren't guesswork | **G** opens the **field guide** (below). |
| Sections for temperature, climate and so on | A **Survival** chapter: day and night (built); climate, temperature, food, water, and death and respawn (being built now for M3); fatigue (M3); fire (M4); shelter (M5). |

**The field guide**
- **Chapters:**
  - **Getting started:** your first day, how progression works, reading the HUD.
  - **How crafting works:** workpieces, pattern work, fracture, timed jobs, quality, curing, wear.
  - **Working the land:** digging, felling, carrying.
  - **Survival:** as above.
  - **Recipes:** one page per recipe.
  - **Materials and tools:** one page per item.
- **Generated from the game data.** Recipe and item pages are built from the data files, not written by hand:
  - A recipe page gives the stock to start with, the tool, the best surfaces, where its quality comes from and what it leads to.
  - An item page says where to find it or how to make it, what it's used for, what it does as a tool and which materials make the best one.
  - New recipes and items get pages automatically, and numbers such as stage ceilings and curing times come straight from the data, so tuning keeps the guide correct.
- **Pattern recipes** show the outline to keep, drawn as on the craft grid.
- **Navigation:** blue links jump between pages, **< Back** returns, and the search box filters the chapter list (try "bark" or "wet").
- **From the craft panel:** the **"Field guide for this (G)"** button, or G, opens the page for the chosen recipe, or for the stock if nothing is chosen yet. Closing the guide returns you to the workpiece.
- **Pages for systems that aren't built yet** carry an orange "Not in the game yet" note and describe the plan. That includes what your friend is building now for M3:
  - standing in the stream soaks you; being wet chills you much faster, and you dry slowly in the air;
  - dying of cold, thirst or hunger respawns you at the start, and your items stay where you died;
  - food comes from F6 for now.
  When each system is built, its page should be updated to match.
- **Checked at startup:** every item must have a recipe or a "how to get it" line in `data/guide.json`, and every link must lead to a page. The guide can't quietly fall behind the data.

The written text is in `data/guide.json`. The generated pages are built by `scripts/data/guide_book.gd`, and the panel is `scripts/ui/guide_panel.gd`.

**Tests:**
- The smoke test has 22 new checks (**260 / 260 pass**):
  - every recipe and item has a page, and every link in every page opens a page;
  - no page is empty or shows a raw `{token}`;
  - planned pages carry the banner, and search finds them;
  - the stage ceilings come from the data, and pattern recipes have a preview;
  - every held item has a HUD line.
- The boot test has 13 new checks:
  - the HUD rows over a workpiece, and the held-item line;
  - G opens the guide on "Your first day"; a link opens its page; Back; G closes;
  - the craft panel's button opens the chosen recipe; Esc and G both return to the workpiece.

**Not seen yet:** the new HUD rows and the guide panel were only tested headless. Their look on screen hasn't been checked.

## Patch 2.1: first playtest fixes

| You found / asked | What changed |
|---|---|
| E on a laid-down stick or stone did nothing | Fixed. E opened the craft panel, but the same key press then reached the panel, which closes on E, so it shut in the same frame. The player now marks E as used. |
| Nothing said what to do after laying stock down | Placing now says what it's on and what to press next, for example "Laid the stick on the ground. Press E on it to choose what to make." With only one possible recipe it names it, or says to hold left mouse for timed jobs. The craft panel also says to choose from the list until you have. |
| Inventory on Tab | **Tab** opens and closes the inventory. I no longer does. |
| A debug menu | **F6** opens it. Four pages: **Items** (spawn any item, the test kit), **Time** (skip 1 h, 6 h, 1 or 2 days, or to the next dawn, noon, dusk or midnight; stop the clock), **Player** (fly, back to the spawn point) and **Game** (quicksave and quickload, graphics preset, performance overlay, controls, benchmark). The hotkeys still work on their own. |

Time skips only move forward, and everything cures for the skipped hours at once. Seasoning and retting stay correct.

Tests: the smoke test has 10 new checks (**238 / 238 pass**). The boot test now presses the real keys (right-click, E, Tab, F6, Esc) through the game's input path, so this kind of bug would have shown up. It now also exits with an error if any of its checks fail.

## Your decisions, as built

| You chose | What it does now |
|---|---|
| Pattern knapping/carving for now (action-based later) | Lay stock on a surface and choose what to make. Pattern recipes show a grid with the outline to keep; you knock or carve cells off the edge. Assembly jobs (twisting, binding, folding) are timed steps: hold LMB on the workpiece. |
| Start with nothing; kit on F6 | A new game starts empty-handed. **F6 → "Give test kit"** adds the six tools and the basket without overwriting anything. |
| Drying and retting in game time | Green wood seasons in **48 game hours** (2 days, about 96 real minutes), in the inventory or on the ground. Fresh nettle and bark ret in **24 game hours**, but only while lying on the ground. Green or fresh stock still works, at lower quality. |

## Gathering

| Resource | Where | How |
|---|---|---|
| Sticks (dead, sometimes punky) | Under trees (~400 in the map) | E picks them up |
| Green sticks | Crown of a tree you fell | E |
| Hammerstones (granite, some limestone) | Along the stream banks (~60) | E: an unworked stone *is* the improvised hammerstone |
| Chert nodules (sound, weathered or flawed) | On the limestone hill east of the start (~50) | E |
| Nettle stalks (fresh) | Nettle patches in the damp valley (~90) | E gathers 4 by hand |
| Birch bark (fresh) | Standing birch (4 sheets) or a birch log (6) | Hold LMB with a **sharp flake**, 3 swings per sheet |
| Wood billets (0.5 m) | Felled logs | Hold LMB with an **axe**: 4 + 40 × radius swings per billet; the log gets shorter |

Lying items are drawn in batches, one draw call per shape, so the extra ~660 objects stay cheap on the minimum-spec GPU.

## Crafting

**Workflow:**
1. Select the stock on the hotbar.
2. **Right-click** it onto a rock, a stump, a log or the ground. It becomes a workpiece lying there.
3. **Press E** on the workpiece and choose what to make. Stock with only one recipe chooses it automatically.
4. Work it:
   - **Pattern** recipes: click cells on the edge to remove them, or hold the mouse to keep striking. Keys 1–6 switch the held tool without closing the panel.
   - **Steps** recipes: the panel closes; hold LMB on the workpiece in the world.

**Rules:**
- Progress is stored on the workpiece, so you can walk away and come back.
- An untouched workpiece can be picked back up. Once work has started, you can only abandon it.
- Only cells on the edge can be struck (work from the outside in).
- **Mistakes:** each outline cell you remove costs ×0.92 quality. One more than the recipe allows ruins the piece.
- **Fracture** (knapping only): a strike can take off one extra neighbouring cell, sometimes from the outline.
  - Sound chert strays about 3.5% of the time at hammerstone quality 50; flawed chert about 19%.
  - It's seeded from the workpiece, so a co-op host computes the same result.

| Recipe | From | Kind | Tool | Also uses | Gives |
|---|---|---|---|---|---|
| Improvised digging stick | stick | 3 steps | hands | | improvised digging stick (ceiling 40) |
| Sharp flakes | chert nodule | 4 strikes | hammerstone | | 3 sharp flakes (cut, carve, peel bark) |
| Stone hand axe | chert nodule | pattern, 18 cells | hammerstone | | hand axe (basic; now also carves, slowly) |
| Stone axe head | chert nodule | pattern, 24 cells, 2 mistakes allowed | hammerstone | | axe head |
| Digging stick (basic) | stick | pattern, 7 cells | flake / hand axe | | basic digging stick |
| Digging stick (refined) | stick | pattern, 11 cells, 2 mistakes allowed | flake / hand axe | | refined digging stick |
| Axe haft | stick | pattern, 6 cells, 2 mistakes allowed | flake / hand axe | | haft |
| Wooden spade | billet | pattern, 38 cells | flake / hand axe | | wooden spade |
| Cordage | nettle stalks | 6 steps | hands | 3 more stalks | cordage |
| Hafted stone axe | axe head | 8 steps | hands | haft, cordage | hafted axe |
| Bark basket | birch bark | 12 steps | hands | 5 more bark, 2 cordage | bark basket |

**Quality of the result.** The normal M1 rule applies, with these modifiers:
- **Raw stock** is scored for the part it becomes. For example, a stick is scored as a digging point when it becomes a digging stick, and as a haft when it becomes a haft.
- **Finished components keep their own quality:** a hafted axe combines its head, haft and cordage.
- **Process modifiers**, clamped to 0.6–1.1 as before:
  - **surface:** knapping ×1.0 on stone, ×0.95 on wood, ×0.85 on the ground; carving ×1.0 on wood, ×0.95 on stone, ×0.9 on the ground;
  - **mistakes:** ×0.92 each;
  - **tool quality:** ×0.9 at 0 up to ×1.1 at 100.
- **Stage ceiling:** the output's stage caps it.

**Example:** a dead oak stick carved into a basic digging stick on the ground with a quality-50 flake scores 66 for the oak × 0.9 for the ground = **Fair 59**. Carved on a stump, it would be **Good 66**.

The panel shows a preview line, "If finished now: …", before you finish.

**Tool stages:**
- Improvised: raw stick, unworked stone.
- Basic: flakes, hand axe, cordage, basket.
- Refined: shaped digging stick, spade, haft, axe head, hafted axe.

Stage ceilings (40 / 70 / 100) cap what each stage can reach. Better tools also strike faster (×0.8–1.2) and produce better work.

All of this is in `data/recipes.json` (patterns, timings, surfaces, penalties) and `data/materials.json` (curing).

## A first session, step by step

1. Pick up sticks under the trees. A stick laid down → "Improvised digging stick" (3 swings by hand).
2. Walk down to the stream for a hammerstone, then east to the limestone hill for chert nodules.
3. Lay a nodule on the rock → **Sharp flakes**. Lay another → **Stone hand axe**, then knap the grid.
4. With a flake:
   - carve sticks into a basic or refined digging stick and a haft;
   - peel birch bark.
5. Gather nettles and spread the stalks on the ground (drop them) for a day. Then twist cordage from 4 stalks.
6. Knap an axe head and haft it (head + haft + cordage), or fold a bark basket (6 bark + 2 cordage).
7. Fell a tree, cut a billet, and carve a wooden spade from it. A stump makes a good bench.

## Controls added

| Key | Action |
|---|---|
| RMB with stock selected | Lay it down as a workpiece (rock, stump, log or ground) |
| E on a workpiece | Choose what to make / open the grid |
| Click or hold on grid cells | Knap or carve them away (1–6 switches tools in the panel) |
| Hold LMB on a workpiece | Work a steps recipe |
| E on nettles | Gather stalks |
| Hold LMB on a birch with a flake | Peel bark |
| Hold LMB on a log with an axe | Cut a billet |

F1 lists these too. Hover text under the crosshair says what each target needs.

## Known limits (left for later, not built)

- Nettle patches don't regrow yet.
- A workpiece resting on a log stays where it is if that log is cut up underneath it.
- Breaking chert in the ground still gives chert fragments (building rubble), not knappable nodules; nodules come only from the surface.
- There's no animation for knapping or carving beyond the panel and the cell blocks shown on the workpiece in the world.

## Open questions for you

1. **Curing times.** Retting takes 1 game day (48 real minutes) lying out, and seasoning takes 2 days. Are those right for the playtest, or should they be shorter for now?
2. **Mistake tolerance.** Each mistake costs ×0.92, and 2–3 are allowed per recipe. Is that too forgiving or too harsh?
3. **Bark.** Birch bark currently uses the fibre rule, so it only "rets" (dries) lying on the ground. Should it dry anywhere instead, like wood?
4. **Chert from the ground.** Should breaking chert cells with a hammerstone also yield nodules?
5. **Field guide: everything at once, or by discovery?** It currently shows every recipe and item from the start. Pages could instead unlock as you find or make things, which keeps some discovery but makes it less of a reference.
6. **Still open from M1.2:** show weight in kg or as a load bar only; should right-click place from the basket when the hotbar has none of an item; should broken tools leave parts.

## Where it lives

M1.2 and M2 are now on `main`, along with a cleaned-up repository: a README, this report, `ROADMAP.md` with the full plan, and `.gitignore` / `.gitattributes` for Godot. From here on, new work branches from `main` and comes back through reviewed pull requests.
