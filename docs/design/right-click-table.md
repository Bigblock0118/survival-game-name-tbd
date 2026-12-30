# The right-click table

Every use of a right click with a held item is one row in one list, so what a click does and whether the player sends it can't drift apart (Block, 2026-12-30; the audit's "one right-click table").

- A row (`RmbRow`) has a name, when it applies (`wants`, which changes nothing), what it does (`use`), and whether the player sends the click for it (`sent` or `sent_when`).
  `at("fire")` keeps it to one kind of aimed thing; `at(RmbRow.ANY_ENTITY)` to any thing.
- Each system makes its own rows in its own file (`static func rmb_...() -> RmbRow`).
- `RmbTable` lists them in the order they are tried: the first row that wants the click takes it.
- `PlaceUses.route` runs the picked row. `RightClick.sends` is true when the aimed thing takes items, a row asks for the click, or the item can be placed or laid down to craft with.
- A row sees one `RmbClick`: the authority, the player, the stack and its slot, the target, and the aimed entity.

A new use: write the row beside its system, add one line in `RmbTable` where it belongs in the order.
`tests/smoke_right_click_table.gd` fails when a row is made and not listed, or sits behind one that takes anything.

Words under the crosshair stay in `scripts/ui/target_hints/`; `RowHints` asks `RmbTable.taker` so its words show only when the table gives that row the click.

Still outside the table: what the player's own code does with a right click before it is sent (holding, throwing, lifting, picking up; `player.gd`), and `RightClick.eats` and `lays`.
