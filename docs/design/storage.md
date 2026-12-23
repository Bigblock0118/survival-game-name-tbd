# Storage, racks and raiders (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Storage (asked for by Block): every container is a slot grid like Minecraft and Vintage Story (decided by Block), its shape in `data/items.json` (`container.grid`).
  A placeable container right-clicked onto the ground becomes placed storage (`Storage`, entity type `storage`) that keeps its contents; E opens its grid above your own, right-click puts the held stack in (any item; food goes in rather than being eaten), and the panel's "Pick it up" takes it back (big storage only when empty).
  Worn baskets can be set down directly: aim at clear ground, open Tab, and press “Set it down” at Back. This sends the existing placement request for `back:0`, and never deposits the basket into an aimed entity. `Storage.placement_refusal` checks the same ground, reach, tall grass, headroom, water and occupancy rules for the player-facing hint and the authority; refusal preserves the container and its contents.
  Q remains an ordinary item drop, not an openable store; the feedback explains how to place the container instead. The first worn-container tip and field guide explain both paths.
  Hold E on it (`TakeUp`, see `inventory.md`) empties a big one into your inventory and picks it up in one go, or picks up a small one with its contents.
  Partial pickup of mixed stacks leaves exactly the materials that did not fit, including the order of sticks in a bundle.
  A lined pit returns one piece of its lining once empty; neither panel pickup nor hold E removes the pit if there is no room for that piece.
  World pickup does not open a hidden storage grid or replace a different open grid.
  Haulers have an additional pickup guard: see [haulers](haulers.md).
  Which right-clicks the player sends to `request_place` is decided by `RightClick` (`sends`, `eats`): a new kind of right-click use needs a line there, or the player never sends it.
  Placed storage keeps its spot (no tinder, trap, block or cell on or in it; it drops when dug out from under, `Storage.settle` from `Settling.items`).
  Moves into open storage use the `store:N` slot addresses of `Storage.view`, never saved.
  Built: the bark basket, a woven grass basket (worn), a coiled grass storage basket (placed only), a split-plank box (placed only), the pack frame (worn) and the raised food cache (placed only, a pole tripod).
  Placed storage whose item has an `item.<id>` pack model (Block's sheet 16: the baskets, the plank box, the pack frame, the raised cache) is drawn from it (`EntityViews._pack_storage`); haulers, bark boxes, jars and pits keep their own looks.
  Racks (asked for by Block, first draft; Block chose pole frames): the clothes rack and the tool rack are placed storage whose `container.accepts` names the categories that go in (clothing; tool and ammo) and any single items (`items`: belt pouches and empty worn baskets on the clothes rack, Block, question 490), checked by `Storage.refuse_item` for right-clicks and, through the view's `store_accepts`, `Inventory.refuse` for moves; `container.rack` makes it stand facing its setter (`yaw`), `RackModels` draws what hangs on it, and `dries_garments` dries wet fur and leather (`Clothing.dry_hung`).
  Raiders (M4.1, `Raiders`, `data/animals.json` "raiders"): each game hour with no player near, an active raider may take a few portions of food from placed storage, scaled by the container's `raid_mult` (`sealed_raid_mult`, a pit lining's `raid_mult`; the raised cache is 0) and less beside a burning fire.
  Food lying on the ground is raided first (Block, 2026-12-21, question 971): an item entity of food rolls each game hour like an open basket (`Raiders.step_ground`, from `Gathering.cure_entity`; `ground_mult` times `base_chance`, the same player, dog and fire guards; seeded by the item's id and the hour, no state kept on the item), and a raid that would hit a store while unguarded food lies within `ground_first_m` (12 m) of it takes the ground food instead (`Raiders.ground_food_near`, `take_ground`) and spares the store.
  A fox or wolf walking in (`WalkIns.pick`) heads for food on the ground before placed storage (`raid_ground`); scavengers (`Predators`) already took meat and fish left on the ground.
  Host only, like the other steps.
