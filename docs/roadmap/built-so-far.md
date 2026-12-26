# Built so far (first drafts)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

These are basic first versions.
Any of their mechanics may be updated as the game progresses.
Only what would break the game or is certain to cause conflicts stays fixed (see "Leave alone" in `CLAUDE.md`).

- **M0, technical spike.** A custom sparse voxel world in GDScript (no voxel module): 256×64×256 blocks in 16³ chunks, threaded meshing, harvesting, trees as entities, saves and a benchmark.
  The go/no-go result was go.
- **M0.1, first playtest fixes.** 0.5 m cells (2×2×2 per block), per-cell hit damage with faster tool timings (this is how per-tool cell removal is built: each tool's damage per swing is tuned in `data/items.json`, against each material's toughness, which is still a table in code), placeholder swing, particles and sounds, technique tree felling (notch, then back cut), and a 1 m jump.
- **M0.2, two-step digging.** Loosen or break, then collect by hand or spade.
  Loose material slumps at about 45°.
  Digging cell by cell takes 1.05–1.13× as long as cutting the whole block.
  The worker threads no longer contend (static functions and packed arrays only).
- **M0.2.1, debugger finding.** The attached Godot debugger runs worker threads one at a time, so `run_without_debugger.bat` was added for real numbers.
- **M1, data foundation.** Materials, traits, conditions and roles in JSON.
  The quality rule: a weighted mean capped at the weakest part + 20, modifiers clamped to 0.6–1.1, stage ceilings 40 / 70 / 100, tiers Poor to Fine.
  Item definitions, a slot inventory, the inventory panel (I) and the debug spawn panel (F6).
- **M1.1, carrying.** Weight no longer caps what you carry; it only slows you. Container size is the main limit.
- **M1.2, hotbar and HUD.** A 6-slot hotbar plus a container worn on the back.
  The hotbar has 8 slots since Block asked for it (2026-12-24); saves from before get the two new slots empty.
  Blocks stack to 16 and cells to 64.
  Tools wear with use, and durability scales with quality.
  A new, clearer HUD.
  `CLAUDE.md` and the smoke-test CI gate were added.
- **M2, gathering and crafting.** A new game starts empty-handed (the test kit is on F6).
  - Gathering: sticks under trees, hammerstones by streams, chert nodules on outcrops, nettle patches, birch bark, crown sticks from felled trees, and raw timber cut from logs (first built as "billets").
  - Raw timber (decided by Block after M3.1): it replaces the billet.
    Felling still leaves a log; cutting the log gives raw timber.
    Raw timber is worked into tools and crafting items (everything billets were used for), or split into firewood (M4; see "Firewood" under M4 Fire).
    The item ID stays `billet`, so recipes and saves don't break.
  - Crafting: lay stock on a stone, wood or ground surface and pick a recipe.
    Pattern recipes are knapped or carved cell by cell to an outline, with mistakes and fracture risk.
    Assembly jobs are timed steps.
  - Recipes: digging sticks (3 stages), sharp flakes, a hand axe, an axe head, a haft, a wooden spade, cordage, a hafted stone axe and a bark basket.
  - Curing in game time: green wood seasons in 48 hours, and fibre rets in 24 hours lying on the ground.
- **M2.1, first playtest fixes.** E on a workpiece opens the craft panel again, laying stock down says what to do next, the inventory moved to Tab, and F6 opens a debug menu (items, test kit, time skips, fly, back to spawn, saves, graphics, benchmark).
- **M2.2, clearer HUD and a field guide.** The crosshair box lists each possible action with its key, including greyed-out ones that say what's missing.
  The held item shows how to use it.
  **G** opens a field guide: written chapters on getting started, crafting mechanics, working the land and survival, plus a page per recipe and per item, generated from the game data.
  The survival chapter covers M3 as built, with its numbers read from `data/survival.json`; fire and shelter have pages marked as planned.
- **M3, survival meters.** All numbers in `data/survival.json`, stepped by the authority in fixed game-minute steps (deterministic).
  - Start: a new game begins at 08:00 in a temperate early spring.
    Air temperature follows the time of day: nights just above freezing (1.5 °C at 05:30), days up to 12 °C (14:30).
  - Body temperature with four hypothermia stages (speed, crafting, sprint), death at 28 °C. Work and walking make heat; shivering burns food.
  - Wetness (decided by Kyle in M3): how wet water gets you scales with its depth at your feet (100 at 1.3 m, chest height, or deeper; decided after the first playtest); you dry slowly in air; wet clothes raise the warmth you need by up to 10 °C.
  - Hydration: drink at water (hold E); death after 12 game hours at 0. Kept: that is secondary enough (decided by Block).
  - Nutrition by what the food is made of, not calories alone: kcal plus protein, fat, starch and greens, each with its own effect when low; a stomach limits eating; cooked food gives more than raw.
    Nine food items, F6 only until foraging arrives in M4.
  - Fatigue (shown as exhaustion since 2026-12-20, asked for by Block): hours awake lower crafting quality and speed; sleep with Z anywhere; time x10 while every player sleeps; the cold wakes you; collapse at 48 h, kept as a last resort (decided by Block).
  - Death and respawn (decided by Kyle in M3): everything carried is dropped where you died; you respawn at the spawn point.
    A death screen (asked for by Kyle, 2026-12-20; first draft built) says what killed you, how long you lasted and where your things lie, with Get up, Load last save and Main menu; questions 1060 and 1061 answered "keep" (Block, 2026-12-21).
    **One life only (asked for by Block, 2026-12-21, question 1062; built, first draft):** New game has a "One life only" switch; in such a world the first death ends it for good (the end screen offers only Main menu, the world can't be loaded again, no going back to an older save while it lasts; `OneLife`, branch `claude/project-thread-27kcd0`; open questions 1390 to 1392).
    **One life in co-op, watching and looking around (Block's answers to questions 1390 (b), 1700 (a), 1391 (c) and 1392 (b), 2026-12-21; built, first draft, branch `claude/project-thread-02vby8`):** in co-op only the player who dies is out for good and the others play on; the out player watches the living (`Spectator`) and can leave; the world ends when every player, here or away, is out; it is saved once more as it ends and can then be opened from Load game with Look around (free flying, never played, saved or hosted); a "One life" badge sits beside the clock (a voxel ember, picked by Block, question 1803; open questions 1800 to 1802).
  - Warmth hook (`GameAuthority.warmth_sources`) for fire and shelter; an F6 stand-in uses it until then.
- **M3.1, crafting depth.** Numbers in `data/recipes.json`.
  - Flaws: nodules have visible flaws (0-1 sound, 1-2 weathered, 2-4 flawed), fixed per workpiece.
    Before the first strike the outline can be moved, turned or flipped on the stock.
    A flaw on or next to a strike adds 40% fracture chance, and the break runs into it; each flaw left inside the finished outline costs x0.90.
  - Risk preview: strikeable cells are tinted amber or red by the chance a fracture costs part of the outline; hovering a cell gives the numbers; "If finished now" breaks the quality down by cause.
  - Salvage: a ruined knap leaves 1 sharp flake per 8 cells struck (up to 3) and a chert core if 16 cells are left; a core gives 2 more flakes.
  - Staged assembly: steps recipes are ordered steps, each with its own tool, swings and parts (taken when that step is done).
    Hafting: carve a socket, seat the head, bind with cordage.
  - Abandoning started work (answered by Block, 2026-12-17, question 16): assembly, repair and weaving give back the piece and every part finished steps used, unchanged; a knapped or carved piece has lost its cells and is gone.
    **First draft built** on `claude/answers-crafting` (`Workpieces._abandon`).
  - Repair: a worn stone edge or wooden point can be re-edged on a surface: full durability, quality x0.90 each time.
  - Broken tools (answered by Block, 2026-12-17, question 4): a hafted tool that breaks leaves the part that survived in its hotbar slot, the worn-out part is lost, and one-piece tools leave nothing.
    Hafted axe: the haft 70%, else the head; stone knife: its handle as a stick 80%; stone-tipped spear: the shaft as a pole 60%, the point 30%.
    **First draft built** on `claude/answers-crafting` (`breaks_leave` in `data/items.json`, `Salvage.broken_tool`).
  - Skill: knapping, carving and assembly, 0-100 from practice (fewer fractures, cheaper mistakes, up to x1.05 quality, never above the stage limit).
    Kept through death.
  - Recipes still describe only the target shape and steps, ready for action-based crafting.
- **M3.2, display units (asked for by Kyle).** Esc menu → **Units** (now Esc → Options... → Accessibility) switches every number the player reads between metric (°C, kg, m, cm) and US customary (°F, lb, ft, in): HUD, inventory, item and tree text, and the field guide (guide text writes `{c:37}`, `{dc:10}`, `{m:5}` for numbers with units).
  It is a player setting kept in `user://settings.cfg`, not in the save; metric is the default.
  The game still computes in metric and the data files stay metric.
- **M4 fire, first draft** (started by Kyle, finished from his draft).
  All numbers in `data/fire.json`; the rules are in `Fires` (`scripts/gameplay/fires.gd`), reached through the authority.
  - Lay a fire: right-click a tinder bundle (made from birch bark) onto the ground, then add sticks (kindling) and raw timber (fuel), up to 16 pieces.
  - Light it by holding LMB on it with a fire drill or bow drill. Stages: laid → tinder → kindling → fuel → embers → out.
  - Only dry wood (seasoned or deadwood) catches from tinder or kindling.
    Once the fire is on fuel, anything catches, green wood too, at half the heat.
    Embers last 1 game hour, and dry wood put on them relights the fire without drilling.
  - Fuel table: burn time from the wood's weight and burn rate (oak lasts longest), heat from its heat value after condition, ease of lighting by condition (dry or not).
  - Heat: up to +14 °C within 1.5 m, fading to nothing at 5 m, through `GameAuthority.warmth_sources`. Wet clothes dry faster by a fire. Light radius by stage.
  - Roasting: up to 4 portions of raw food on a burning or glowing fire turn into their `cooks_into` item after 12 game minutes.
  - About 50 dead fallen logs (deadwood or punky) lie near trees. Fires are saved as entities and stepped with the meters, minute by minute. Save version 7.
- **M4 firewood, kindling and woodpiles, first draft.** Rules in `Firewood` and `Woodpiles`, numbers in `data/fire.json`.
  Swing an axe at raw timber on the ground to split it into firewood plus kindling and scraps (hand axe 60%, hafted axe 80% firewood); swing an axe or flake at firewood or a stick for kindling.
  Wood seasons only in a woodpile (raw timber 48 game hours, firewood 24, kindling and scraps 12).
  Dry scraps are tinder; whole sticks are half as good as split kindling.
  Save version 8.
