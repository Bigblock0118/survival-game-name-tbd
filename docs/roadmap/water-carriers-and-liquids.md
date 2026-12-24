# Water carriers and liquids (asked for by Block, 2026-12-17)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Status

- **Water carriers** (moved from the status table in `ROADMAP.md`, 2026-12-18): Birch-bark bucket, deerskin waterskin, hollowed log trough, pouring and drawing between containers, liquid kinds: first draft on main (PR 163). Block's answers to questions 250 to 254 (2026-12-18): the log pail, the big dugout trough with fire hollowing, broth and rendered fat are on main as first drafts; milk waits for goats or sheep (question 333)

## Plan

Block asked for buckets for carrying water and other liquid storage, or their Stone Age equivalents.
**Block chose (2026-12-17): carriers, a trough and pouring** (over carriers and pouring only, or adding a hollowed wooden pail as well).
The small containers already built (bark container, bark tub, clay pot, bladder flask, paunch bag) stay as they are.

- **Built (first draft, on `claude/project-thread-wxogxa`):**
  - **Birch-bark bucket** (`bark_bucket`, 8 l): 4 birch bark folded tall, white side out, stitched with 4 root lashing, a handle of 2 withies lashed through the rim, and the optional pitch seal (2 pitch) like the tub.
    Unsealed it leaks a little faster than the tub.
    It is a vessel: it sets down, boils with hot stones and sits in a stream like the tub.
  - **Deerskin waterskin** (`waterskin`, 12 l): 2 leather cut to shape, laced with 3 cordage, an optional stitched seam (with a bone awl or needle) and an optional tallow seal.
    It seeps very slowly unsealed and can't be set down or boiled in; it is carried (its water adds its weight).
  - **Hollowed log trough** (`log_trough`, 30 l): 2 raw timber hewn flat and hollowed with the adze or an axe (`hew`).
    It doesn't leak.
    It is a vessel set down at camp; it can't be filled in the hand at a stream and can't be lifted while it holds anything (`lift_full: false`), so it is filled and emptied with a bucket or skin.
    Kept animals drink from it like any filled vessel in a pen.
  - **Pouring and drawing (`Liquids`):** right-click a set-down vessel with a container pours into it when yours holds something and it has room, otherwise draws from it into yours; Shift+right-click a set-down vessel always draws; Shift+right-click anywhere else pours a container out.
    Drawing is refused while the vessel has food or stones in it.
  - **Liquids:** the litres stay in the stack's `water_l` (saves keep loading); a new stack key `liquid` names the kind (no key = water), listed in `data/survival.json` hydration "liquids" (name, drinkable).
    Pond water keeps its `unsafe` flag and spreads it to what it's poured into; honey water fermenting into mead (`brew_*`) is its own kind and moves only into an empty container, keeping its strength.
    Two different liquids never mix.
    The birch sap thread adds `birch_sap` as the next kind.
  - Icons for all three (generator `textures/generator/icons_water.py` in the project files); a set-down bucket is drawn as a tall bark body with a withy handle, the trough as a hewn half log.
- **Next steps / open:** questions 250 to 254.
- **Broth and rendered fat (decided by Block, 2026-12-18, question 254; first draft built on `claude/project-thread-izmrp6`, `FoodLiquids`):** meat, fish, bones, fat and marrow boiled in a pot or tub (`broth_kcal` on the raw item) turn the water into the liquid `broth`; the stack keeps `broth_kcal`, shared by litres when poured (`Liquids.SHARED_KEYS`) or sipped (`Liquids.sip_kcal`), so boiling it down makes it richer.
  Tallow or animal fat right-clicked onto a burning fire while carrying a container that doesn't leak melts into it as `rendered_fat` (`melt_l` a piece; it can't be drunk); a container of it right-clicked onto a fat lamp fuels the lamp (`fuel_l` per lamp `fuel_h`).
  Milk waits for kept goats or sheep (question 333).
  Broth keeping (Block, question 450): first draft on main (pull request 600); ages at the same temperature-based rate as milk, boiling fresh broth resets its age, and spoiled broth is no longer drinkable.
  Rendered fat sets on main (question 451, PR 670).
  On `codex/fat-cure-pass` for review, a cold fraction alone no longer keeps a ground container in the curing pass.
  Next: review and playtest the keeping time.
