# Tool heads, materials and hafting (decided by Block)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

A framework so that metal tools slot in later without new tool code.
History supports it: Ötzi's copper axe (about 3300 BC) was a copper blade in a forked yew haft, glued with birch tar and bound with leather, the same steps as stone hafting; native copper was hammered into hooks, awls, knives and points (the Old Copper complex of the Great Lakes, from about 6500 BC); bronze and iron changed the hafting itself (flanged axes and palstaves, then socketed heads, then shaft-hole axes that need no binding).

- **Form and material are separate.** One head item per form (axe head, knife blade, spear point, arrowhead, scraper, fish hook, adze head), with its material in the `cutting_edge` part, as today.
  Chert is knapped, bone carved, copper cast or hammered, but each makes the same form, so a recipe such as "haft a spear" takes any point.
  The same idea as one cordage item with a material part.
- **Actions belong to the form, scaled by the material.** A small table in `data/` says what each form does (a knife butchers and carves; an axe chops and splits).
  The material's traits (hardness, toughness and a new edge-retention trait) scale speed and durability, so copper, bronze and iron are new rows in `materials.json`, not new tools.
- **The hafting method is data.** Each form lists the methods it allows: lashed (socket and binding), glued (adds the resin or tar step), socketed and shaft-hole (metal only; no binding).
  A method adds or skips steps in the assembly recipe and caps durability.
  Stone and early copper are lashed or glued; bronze adds socketed; iron adds shaft-hole.
- **Heads and hafts wear separately.** The head loses its edge; the haft can crack. This ties into open question 4 (broken tools leaving parts).
- **Repair follows the material.** Stone is re-knapped (×0.90, as built); copper is cold-hammered and ground (already decided for M8); bronze and iron are whetted with little quality loss.
- **Ammunition is its own category.** Arrows and darts stack (tools stack to 1), and a stack averages quality, like food.
- **Traps and carcasses are entities** stepped in game time by their own helper (like `Fires`), with outcomes rolled from the entity's stable ID and game time, so they stay deterministic for co-op.
- **Compatibility:** existing item IDs (`stone_axe_head`, `hafted_stone_axe`, `chert_flake`) are used by saves and recipes.
  Keep them and add a form field, rather than renaming them (see "Leave alone" in `CLAUDE.md`).
  When to make the change is open (question 26).
- **Built, first step (M4.1 batch 4, first draft; `data/tool_forms.json`):**
  - Every tool and head names its `form`: flake, scraper, hand axe, knife, axe, axe head, point, spear.
  - A form's `tool` block is shared by every item of that form, and an item's own block overrides it action by action (`ToolDefs.tool_data`).
  - A form's `edge_role` scales durability by that part's material: the new `edge_retention` trait divided by `edge_ref`, so chert is x1.0 (`ToolDefs.edge_mult`).
    Bone and metal heads only need materials rows.
  - The first new head is the **spear point** (knapped from a sharp flake; same item whatever its material).
    It hafts onto a pole as the **stone-tipped spear**: carve the split, seat the point, glue it (optional), then bind.
  - **Birch tar** (the slow first rung of Block's birch-tar ladder: 8 dry birch bark burned against a cold stone beside a fire) is the best glue, x1.15.
    Ochre pitch is x1.12 and spruce pitch x1.08.
    Every hafting glue step now tries it first.
  - Hafting methods are listed per form, but they don't yet add steps or cap durability.
  - Heads and hafts don't wear separately yet (question 4).
- **Built, second step (M4.1 batch 4, bone working, first draft):**
  - **Bone** is a material (category `bone`, `edge_retention` 35, so a bone edge lasts half as long as chert).
    The `cutting_edge` role also takes bone (a role's `also` list), so the **spear point** can be ground from a bone splinter: same item, bone material.
  - A hammerstone cracks a bone into 3 **bone splinters** (a burin grooves bone and antler into blanks too: see the 2026-12-21 step below; a sharp flake still grooves and whittles the older recipes).
    Splinters are whittled and ground on a stone into a **bone awl** and an **eyed bone needle** (new craft action `stitch`; the needle is faster).
    A whole bone makes a **pressure flaker** (new craft action `flake`; bone for now, the antler tip waits for deer, question 24).
  - **Pressure flaking** is an optional last step of the spear point and the scraper when a flaker is carried (x1.08).
    **Stitched seams** are an optional step of the fur cloak, foot wraps and mitts when an awl or needle is carried (x1.1).
    Optional steps that need a tool run only if the tool is already carried.
  - Not yet: fewer fractures when pressure flaking.
  - **Built, burin and groove and splinter (Block's plan of 2026-12-16, first draft 2026-12-21):** form `burin` (`groove` tool action, a chert flake with a chisel corner), antler blanks, bone fishhooks, the bone hook and line and blank barbed points; see `docs/design/crafting.md`.
  - **Built, antler awls and needles (question 1311, Block 2026-12-21: clearly better, in quality and speed):** an antler blank makes an antler awl or eyed antler needle (`antler_awl`, `antler_needle`, own names), about 25% faster to stitch; the bone-splinter route stays.
- **Best materials shown (asked for by Block, 2026-12-23: "we need clearer indication of which material work best for which tools"; first draft on main, pull request 538):**
  Every tool part ranks the materials it can really be made of, with edge life on edge parts: on each field guide item page (multi-part tools too), on a new "Choosing materials" page, in the inventory details (a tool's parts, and where a stone, stick or fibre ranks) and in the knapping and carving list.
  Design in `docs/design/material-advice.md`.
  - **Chopping heads count toughness (decided by Block, question 3130, 2026-12-23).** Axe, adze and hand axe heads (forms `hand_axe`, `axe`, `axe_head`, `adze`, `adze_head`) score by a new `chopping_edge` role that counts toughness, and wear by edge retention and toughness together against chert's, so quartzite and basalt make the best and longest-lasting axes while flint and chert stay best for blades.
    Before, every head used `cutting_edge`, so the guide called quartzite and basalt the best axe stones while the scores put them below flint and chert.
  - **The crosshair box says what a tree's wood or a loose stone is best for (decided by Block, question 3131, 2026-12-23):** one short line, such as "Yew: the best wood for hafts, digging sticks, spades and more".
- **Built, third step (M4.1 batch 4, bows and spear-throwers, first draft):**
  - **Elm and yew trees** (question 26, Block: species added when an item needs them): elms along the lowland waters, the odd yew under the forest canopy and in the hills, with their own bark, crown, leaf-card and end-grain art and shapes (a vase-shaped elm, a low dark dome of yew).
    Felled, they give elm and yew raw timber.
    Every other tree kept its place.
  - **Bow staves** (question 30, Block: a pattern recipe with knots, like chert nodules): wedges split raw timber into 2 staves; any wood works, but the new `bow_limb` role scores yew best, then elm.
    A stave is carved to the bow's outline on a 16x4 grid; it shows 1 to 3 knots (a recipe's own `flaws` range), which can be kept out of the outline by moving it, and cost quality left inside.
    Then nocks are cut and a **bowstring** (3 sinew, or 3 cordage twisted together) strings it into a **bow**.
  - **Ammunition** is its own item category (`ammo`): arrows and darts stack and average their quality, have no durability, and carry their own `ammo.damage`.
    **Arrowheads** (a new head form) are knapped from a sharp flake (optional pressure flaking) or ground from a bone splinter.
    An **arrow** is a withy shaft, an arrowhead (optionally glued, birch tar best), feathers and sinew; a **dart** the same, made for the spear-thrower.
  - **Shooting** (`Hunting.shoot`): a launcher's `shoot` action names its ammunition, range, power and draw time.
    Right click shoots one carried arrow or dart along the aim: damage is the ammunition's times the launcher's power, moved by their mean quality; it lands where it stops (pick it up) or breaks (25% on a hit, 10% on a miss).
    The bow reaches 45 m, the **spear-thrower** (question 31: carved from a stick, with a hook) 32 m with harder-hitting darts; a thrown spear 12-14 m.
  - Not yet: fewer fractures from a pressure flaker, bow wax or fat (question 9), a quiver, and shooting arcs (shots fly straight for now).
- **Built, fourth step (M4.1 batch 4, net and pit trap, first draft):**
  - **Fishing net:** 12 cordage knotted into mesh, with 2 birch bark floats and 2 hammerstone sinkers.
    It is a water trap like the basket trap, but catches twice as often, and each catch brings in 1 to 3 trout (a trap kind's `count`).
  - **Pit trap:** a pit cover (a light lattice of 6 sticks under 2 leaf litter) laid over the floor of a pit dug at least 1.5 m deep and no wider than a block, so it lies level with the ground.
    For now it catches wolves and the odd hare; deer and boar join its catch with batch 5.
    Drive fences wait for the herds.
  - The bow and stone-tipped spear are marked two-handed, like the wooden spear and leister (Block's off-hand rule, question 50).
  - Placed art: the set net shows its float line, birch-bark floats, diamond mesh and stone sinkers; the pit cover a stick lattice under leaf litter.
    Not yet: stakes in the pit floor.

**A "made from" line on tools (decided by Block, question 2217, 2026-12-22: a short line on tools only):** inspecting a tool shows a short line naming what it was made from, such as "copper from malachite, ash haft".
Other items keep only what changes how they work, as now; no full production history is kept on items.
First draft on branch `codex/tool-material-descriptions`: inspect reads the saved material of each tool part, e.g. "copper head, oak haft".
The crucible does not yet retain ore provenance, so the line reports the metal without inventing a source; recording ore origin would need a separate decision and implementation.
Next: review its readability and verify in the playtest.
