# Storage, racks and raiders (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Storage (asked for by Block): every container is a slot grid like Minecraft and Vintage Story (decided by Block), its shape in `data/items.json` (`container.grid`).
  A placeable container right-clicked onto the ground becomes placed storage (`Storage`, entity type `storage`) that keeps its contents; E opens its grid above your own, right-click puts the held stack in (any item; food goes in rather than being eaten), and the panel's "Pick it up" takes it back (big storage only when empty).
  Hold E on it (`TakeUp`, see `inventory.md`) empties a big one into your inventory and picks it up in one go, or picks up a small one with its contents.
  Which right-clicks the player sends to `request_place` is decided by `RightClick` (`sends`, `eats`): a new kind of right-click use needs a line there, or the player never sends it.
  Placed storage keeps its spot (no tinder, trap, block or cell on or in it; it drops when dug out from under, `Storage.settle` from `Settling.items`).
  Moves into open storage use the `store:N` slot addresses of `Storage.view`, never saved.
  Built: the bark basket, a woven grass basket (worn), a coiled grass storage basket (placed only), a split-plank box (placed only), the pack frame (worn) and the raised food cache (placed only, a pole tripod).
  Placed storage whose item has an `item.<id>` pack model (Block's sheet 16: the baskets, the plank box, the pack frame, the raised cache) is drawn from it (`EntityViews._pack_storage`); haulers, bark boxes, jars and pits keep their own looks.
  Racks (asked for by Block, first draft; Block chose pole frames): the clothes rack and the tool rack are placed storage whose `container.accepts` names the categories that go in (clothing; tool and ammo) and any single items (`items`: belt pouches and empty worn baskets on the clothes rack, Block, question 490), checked by `Storage.refuse_item` for right-clicks and, through the view's `store_accepts`, `Inventory.refuse` for moves; `container.rack` makes it stand facing its setter (`yaw`), `RackModels` draws what hangs on it, and `dries_garments` dries wet fur and leather (`Clothing.dry_hung`).
  Raiders (M4.1, `Raiders`, `data/animals.json` "raiders"): each game hour with no player near, an active raider may take a few portions of food from placed storage, scaled by the container's `raid_mult` (`sealed_raid_mult`, a pit lining's `raid_mult`; the raised cache is 0) and less beside a burning fire.
