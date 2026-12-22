# Pouch slot text (2026-12-22)

Asked for by Block: the woven grass pouch said it goes in the back slot, but a pouch hangs from a belt loop.
The guide page and the hotbar line told every container item to go on the back.
Now a pouch (an item with a `pouch` block: bark, woven grass, cloth, leather) says it hangs from a belt loop and shows the heaviest single item it takes (`Belt.pouch_max_kg`, through `Units`).
Only containers worn on the back (`wear: back`) say back slot.
Checked in `tests/smoke_guide.gd`.

## Follow-up: pouches need a belt (Block, 2026-12-22)
The pouch's guide page, hotbar line and the guide's Pouch entry now say it needs a worn belt and where to get one.
A cord belt is braided from 4 cordage with no tool (recipe `cord_belt`), so a belt is reachable early; the page links its recipe.
The belt's refusal message now mentions pouches too.
