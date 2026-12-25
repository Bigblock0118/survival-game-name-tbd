# Crafting (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Crafting (M2, deepened in M3.1) is **pattern-based for now**: lay stock on a surface as a workpiece, choose a recipe, knap or carve grid cells off the edge to match the outline.
  The plan is to move to action-based crafting once the core systems are fleshed out; recipes describe only the target (outline, steps), so that switch changes the input, not the data.
  Recipes live in `data/recipes.json`.
  - **Worked in the world, not in a window (Block's playtest, 2026-12-19).** E on a workpiece opens a short list beside the crosshair (`CraftPicker`, question 780): what the stock can become (rows from `CraftInWorld.rows`, makeable first, the rest greyed with why), then picking it back up, taking it apart or abandoning it.
    The mouse stays captured: scroll or move the mouse to pick, left click (taken on release, so the held button doesn't strike) or E takes it, G opens the highlighted recipe's guide page, right click, Esc or Q closes.
    While a knapping or carving recipe is highlighted, its outline is drawn on the stone inside the blank's edge (`CraftInWorld.preview`, `player.outline_preview`).
    Weaving and coil pots are worked where they lie too, and the crafting window (`CraftPanel`) is gone (Block, 2026-12-20, questions 781 and 782): every workpiece, the loom's cloth included, opens the same pick list.
    While a weave or a coil pot is highlighted, the mat's edge or the pot's wall is drawn where it will be.
  - The look (asked for by Block, first draft): `WorkpieceModels` draws the piece in the world (one shaped mesh, thickest inside, with the struck-off flakes or shavings around it, stock outside the outline darker), and the player draws the outline to keep as a dashed gold line on it (`WorkpieceModels.outline_lines`).
    Since 2026-12-20 (Block's playtest: "chert changes drastically from world model to crafting", "knapping and carving are too small"; open question 1180) the piece is built of small cubes like the voxel items, in its stock's own colours: a knapping piece takes the palettes its stone's ground model was drawn from (`knap` in the stone's `by_material` entry in `data/items.json`: the pale rind where it was never worked, the stone inside where flakes came off, now and then a fresh scar), a carving piece its species' bark with fresh pale wood where it was carved (a split billet or stave shows its split face on top).
    Its cells are a fixed size, 7 cm for stone (`CELL_STONE_M`, three cubes across) and 6 cm for wood (`CELL_WOOD_M`, two cubes across), so the 8 by 8 knapping blank lies 56 cm across and a stick's 3 by 12 lies 72 cm long; before, every grid was squeezed into 42 cm.
    The piece stands up to 15 cm thick for stone; aiming picks the first cell column the look ray meets (`cell_at`), so a cell hidden behind a taller one isn't struck by mistake, and the aimed-cell box and the outline sit on the cubes' tops (`cell_tops`, kept for the last few pieces since aiming asks every frame).
    A rebuild after a strike takes about 2 to 4 ms.
  - Every other workpiece (steps and repair work, and a knapping or carving stock before its recipe is chosen) is drawn as its stock lies on the ground: the same model, ground size and lie as the item (`EntityViews._stock_model`), and is as big to aim at (`WorkpieceModels.aabb`); before 2026-12-20 it was a placeholder shape, so a hide being scraped was a 7 cm tile (Block: "many models are missing like hides, scraped hides").
    The clay still to use beside a coil pot is the clay's ground model too.
    Steps work shows each part already taken beside the stock (a haft's head, cord, glue; asked for by Block, 2026-12-21, question 1182): `EntityViews._assembly_parts` draws every stack in the workpiece's `taken` as its ground model `ASSEMBLY_GAP` (0.34 m) out, alternating sides nearest first, up to `ASSEMBLY_PARTS_MAX` (6); the parts go back in the inventory or into the finished piece as before.
    `CraftLook` now only says whether a stock is drawn as stone or wood; the window's grid it drew went with the window.
    The player aims at a cell (`WorkpieceModels.cell_at`, target `cell`), draws it by risk (white, amber, red, gold on the outline, dim when it can't be struck) and left click sends `request_craft_strike` (Block).
  - The crosshair box at a knapping or carving piece (`CraftInWorld.pattern_target`) shows cells left, mistakes, flaws, "If finished now" with what moves the quality, the aimed cell's risk and the keys; it sits lower while you aim at the piece (`HUD.target_low`).
  - Stone has visible flaws; the outline can be moved, turned or flipped before the first strike: on the piece, R turns it and Shift+R mirrors it (sliding to the nearest place it fits; `Crafting` ops `turn_fit`, `flip_fit`), and right-clicking a cell moves its middle there (`at:X,Y`).
  - Waste cut free of the outline falls away by itself (asked for by Kyle, 2026-12-18): after every strike, stock no longer joined side to side to any outline cell is removed (`Crafting.drop_loose`), so a piece finishes as soon as its shape is free instead of waiting for a stray corner to be struck off cell by cell.
    It works the same in knapping and carving, is never a mistake, and the strike's result carries `loose` (cells that fell).
    Flaws near a strike raise the fracture chance; flaws left inside cost quality.
    The aimed cell is boxed by risk and the crosshair box breaks the quality down.
    A stick has over 20 recipes: the pick list shows nine at a time and scrolls (Kyle asked for the long list to scroll, 2026-12-18).
  - A ruined knap leaves flakes and possibly a core (salvage).
  - Knapping stones (Block, 2026-12-20: "more stones should be nappable beyond chert", "nappable stones should be larger"; open questions 1040 to 1044): chert, flint, quartzite, vein quartz, basalt and obsidian all knap, as the one item `chert_nodule` ("Knapping stone", about 20 cm and 2 kg) with the stone as its part material, so every knapping recipe takes any of them.
    A stack is named and drawn by its stone (`by_material` in `data/items.json`, `ItemDefs.stack_name`): a flint nodule, a quartzite cobble, an obsidian lump; cores the same (`chert_core`, "Stone core").
    Recipes pass the stone on (`"parts": [{"from": "input"}]`), so a tool takes its stone's traits: flint knaps best, chert and quartzite well, vein quartz and basalt worse, obsidian sharpest but quick to dull.
    Breaking rock sometimes frees one (`quarried` is a list: chert from chert, flint from limestone, quartz from granite, quartzite from sandstone, basalt and obsidian from their own rock; `Salvage.quarry`).
    Only fine-grained chert, flint and quartzite gain from heat-treating (`data/fire.json` heat_treat `materials`; `HeatTreating.bury` refuses the rest).
  - Choosing what to make (Block, 2026-12-19; `CraftChoices`, open questions 830 to 836): every list that picks a recipe takes its rows from `CraftChoices.entries` and `visible_entries`.
    What can be made now comes first, by group heading (`data/recipes.json` "choices"); what lacks parts, a carried tool, dry wood or the right surface comes last under "Missing something", greyed, saying what it lacks, and can still be chosen.
    The held tool narrows the list to what it starts (plus work by hand), with the rest behind "Show N more"; an empty hand shows all (the crafting window's typed filter went with the window; the pick list keeps the mouse captured, so it has none).
    The pick list by the crosshair gets the same rows through `CraftInWorld.rows(e, authority, pid, show_all)`, with heading rows the selection skips.
    The last recipe chosen from each stock item is kept in the player (`craft_last`, saved with the player) and heads the list; laying that stock again sets the piece to it at once (E still changes it before the first strike).
    The crosshair box names the likely craft (`CraftChoices.likely`: last pick, then the field guide's early loop, then what the held tool starts and isn't carried yet) for stock in hand at a spot to lay it and for an unchosen workpiece.
  - Assembly in the hands (Block, 2026-12-19; `HandAssembly`, `request_hand_work`): with a recipe's stock in one hand and a part it uses in the other (an axe head and a haft), holding R works the steps recipe swing by swing with no workpiece and no list.
    Tool stages use the best carried tool for the action, which wears; optional glue runs when its items are carried; a fire stage needs a fire beside the player.
    Nothing is taken until the last swing, when the off-hand's part goes first; the piece's quality is worked out as on a workpiece on the recipe's lowest surface.
    Knapping, hewing, driving wedges, cold-hammering and sealing still need a workpiece; swapping what a hand holds drops the job.
  - Copper in place of cordage (Block, question 1905 (a), 2026-12-22): a stage's `alt` can carry a `bonus` (`[label, modifier]`, above 1 and at most 1.1), added to the piece's modifiers when that alternative is used (`Workpieces.stage_variant`); copper nails and strap hinges stand in for the lashing and hinge loops of plank doors, shutters and boxes, and a coil of copper wire for the cordage binding a hafted tool's head, each a little better; the first alternative the player carries everything for is used.
  - Liquids as uses (Block, question 1332, 2026-12-21; `LiquidUses`): a liquid in `data/survival.json` hydration "liquids" with `use_l` can be named in a stage's `uses` or `alt` like an item (`{"honey": 1}`, one unit `use_l` litres, a comb's worth).
    `Workpieces.missing` counts it across every carried container (the off-hand's too) and `Workpieces._take` draws it out when the stage is done; nothing is given back if the work is abandoned.
    In the hands a jar holding such a liquid is the part of that name (`HandAssembly.match_recipe`): cooked meat or fish, or a flatbread, in one hand and a jar of honey in the other, hold R, make honey food with no comb (the four honey recipes list `honey` first in `alt`).
  - Assembly jobs are ordered steps (hold LMB on the workpiece), each with its own tool and parts.
    A step can be optional (skipped when you lack what it uses, the last step too; gluing a hafted head with spruce pitch raises quality, and an `alt` lets it use ochre pitch first for more) or need a fire beside the workpiece (warming resin into pitch).
  - Worn stone edges and wooden points can be re-edged: full durability, a bit lower quality each time.
    A stone knife (a sharp flake in a handle) can instead get a new flake (`replace_part` repair).
  - A hafted tool that breaks leaves the part that survived (`breaks_leave` in `data/items.json`, rolled once in `Salvage.broken_tool`; Block, Q4).
    Abandoning started assembly, repair or weaving gives the piece and every part used back unchanged; abandoned knapping or carving is lost (`Workpieces._abandon`; Block, Q16).
    If a mixed returned stack only partly fits the inventory, the exact untaken materials drop beside the workpiece (`Inventory.drop_front`), retaining their species and quality.
    When a carried tool breaks during hand assembly, any surviving part that will not fit in the inventory drops at the player's feet instead of disappearing.
    In co-op the piece and every part go to whoever takes it apart, and whoever laid it (workpiece `by`) or put a part in (`taken_by` beside `taken`, kept by `Workpieces.note_taken_by`; anything that adds to `taken` calls it) is told (Block, Q530; see "Others' things" in `docs/design/coop.md`); a weave or coil that unpicks itself does the same.
  - Weaving (M4.1, Block's design) is its own recipe kind `weave` (`Weaving`): rows of X (over) and O (under), worked row by row with left click (over) and right click (under).
    Wrong crossings are mistakes, and too many unpick it.
    It is chosen from the pick list like everything else and woven where it lies (Block, 2026-12-20, question 781; `HandWorkModels`): the stock becomes a mat on the ground, the warp stakes running front to back and a strip of weft for each crossing woven, over or under its stake (red where it is wrong).
    The row being worked is framed in gold, with the pattern on each crossing still to weave: a gold bar across the stake for over, a pale blue mark along it for under; the aimed crossing is boxed in the colour it wants, dim when it can't be woven now.
    One click weaves one crossing (`request_craft_weave`); a click made while the last crossing is still being worked is kept and done next (`player._queued_work`), and holding the button does not sweep.
    First draft on branch `codex/interrupted-crafting-refunds` (pull request 618): missing extras pause a weave before changing any crossing, so replenishing the stock can finish the same piece and the materials are charged just once at completion.
    The crosshair box (`CraftInWorld.weave_target`) shows crossings and mistakes, "If finished now", what the aimed crossing wants and the keys, and sits lower like knapping's (`HUD.target_low`).
    The basket fish trap is woven.
  - Cord is twisted the same way (Block, question 1493, 2026-12-21): a weave recipe with `"twist": true` has a row per strand and a cell per turn, left click twists and right click wraps it over the next strand, with the Spinning skill (`Twisting`, `TwistModels`; [cordage](cordage.md)).
  - Spinning thread and weaving cloth on a loom: see [spinning and weaving](spinning-and-weaving.md).
  - Tool forms (M4.1 batch 4, Block's framework): each tool or head names a `form` in `data/tool_forms.json`.
    The form's actions are shared and the item's own `tool` block overrides them (`ToolDefs.tool_data`), and the edge material's `edge_retention` scales durability (`ToolDefs.edge_mult`).
    Axe, adze and hand axe heads are `chopping_edge` parts, which score and wear by toughness too (Block, question 3130; `docs/design/material-advice.md`).
    A head such as the spear point is one item whatever its material.
    Hafting glue steps try birch tar first, then ochre pitch, then spruce pitch.
    A stage can name a tool `form` as well as its action (the plank's optional adze dressing), and a recipe's `tool_bonus` ({form, action, name, mult}) adds a named quality bonus when every stage with that action used that form (posts and beams hewn with the adze; Block, question 187).
    A stage can also name the edge's material category with `"edge": "metal"` (`Crafting.edge_category`, read from the tool's `cutting_edge` part): the mills' axle and post want a copper adze or axe (Block, question 1470).
  - Bone working (M4.1 batch 4): bone is a material (a role's `also` list lets `cutting_edge` take it, so the spear point can be bone).
    A hammerstone is struck from a hard round stone laid on solid rock, by hand (`hammerstone_from_round_stone`; Block, 2026-12-25); a recipe that lists `stones` takes only those (granite, quartzite, basalt here) and shows its `refuse` text for another (`Crafting.stone_refusal`), where `metals` hides the choice.
    A hammerstone cracks a bone into splinters, ground on stone into an awl or eyed needle (`stitch` action) or a bone point; a whole bone makes a pressure flaker (`flake` action).
    Optional steps that need a tool (pressure-flaking points and scrapers, stitching fur clothing) run only when that tool is carried, and add a named quality bonus.
  - Antler working (Block, 2026-12-21): a **burin** (form `burin`, tool action `groove`, counted as the Carving skill; `Crafting.tool_word` "a burin") is knapped from a sharp flake.
    Grooving with it is how the groove-and-splinter recipes free blanks: `antler_blanks` (an antler gives 3 `antler_blank` and a tine), then `antler_fishhooks` and `bone_fishhooks` (2 `bone_fishhook` from a blank or a bone splinter; the part keeps its material) and `antler_barbs` (2 `barbed_point` from a blank).
    Antler awls and needles (question 1311, answered by Block 2026-12-21: clearly better): `antler_awl` ("Antler awl") and `antler_needle` ("Eyed antler needle") take an `antler_blank`, with their own items, icons and ground models.
    Antler scores about 10 quality points higher than bone for a bone tool (toughness 85 against 60) and lasts about 25% longer (edge retention 40 against 35); their own `tool` block makes them stitch about 25% faster (awl 0.75 against 0.6, needle 1.5 against 1.2; questions 1450 and 1451, answered by Block).
    The bone-splinter recipes and items (`bone_awl`, `bone_needle`) stay.
    A `bone_fishhook` tied to cordage is a `bone_hook_line`, a water trap kind in `data/animals.json` (1.25 times a gorge line's catch, like `gorge_line` and `copper_hook_line`).
    The older antler recipes (soft hammer, pick, tine routes) need only a flake and stay.
  - Bows (M4.1 batch 4): a recipe can name its own `flaws` range (the knots in a bow stave).
    Ammunition is its own item category (`ammo`: stacks, no durability, `ammo.damage`); a launcher's `shoot` tool action names its ammunition, range, power and draw (`Hunting.shoot`, right click).
    The bow shoots arrows, the spear-thrower darts.
  - Knapping, carving and assembly skills grow with practice and are kept through death.
