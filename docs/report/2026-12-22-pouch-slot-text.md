# Pouch slot text (2026-12-22)

Asked for by Block: the woven grass pouch said it goes in the back slot, but a pouch hangs from a belt loop.
The guide page and the hotbar line told every container item to go on the back.
Now a pouch (an item with a `pouch` block: bark, woven grass, cloth, leather) says it hangs from a belt loop and shows the heaviest single item it takes (`Belt.pouch_max_kg`, through `Units`).
Only containers worn on the back (`wear: back`) say back slot.
Checked in `tests/smoke_guide.gd`.
