# Milk souring, curds and cheese (2026-12-22)

Block's answer to question 420 (a): milk sours over a day or two into soured milk, then curds and cheese are the way to keep it.
Branch `claude/project-thread-xodqsd`; design in `docs/design/dairy.md`, questions 2050 to 2053 in `docs/questions/q2050-milk-and-cheese.md`.

What the player sees:

- Milk from a kept goat or sheep no longer keeps for ever: it sours into soured milk in a day or two, faster on a warm day and slower in a pit, cellar or cave; a lid doesn't help.
  Its line says "(fresh)" or "(turning sour)".
- Soured milk set on the embers as a pot (or boiled with hot stones) splits into curds and whey when it boils; fresh milk brought to the boil starts over.
- A cloth or grass basket right-clicked onto that pot or a set-down vessel strains out fresh curds (two handfuls a litre through a cloth) and leaves whey, a thin sour drink.
- Curds in both hands with a hammerstone carried, hold R: three young cheeses from four curds.
- Young cheese hung on a drying rack ages into hard cheese in about ten days (keeps four months), or smokes beside a fire into smoked cheese (five months).
- Milk, soured milk, curds and whey or whey left far too long go off and can't be drunk.
- Field guide page "Milk, curds and cheese".

How it works: the `Dairy` helper ages milk liquids by `Spoilage.temp_mult` in the curing pass, curdles soured milk from `UnsafeWater.on_boil`, and strains through `PlaceUses`; the cheeses use the existing rack drying and smoking.
`Storage.step`'s air calculation moved into `Storage.keep_place` and `keep_air_c` so milk in storage feels the same cool as food there.
No new `request_*` and no save version change.

Art: icons and ground models for fresh curds and the three cheeses from `tools/items/cheese_art.py` (preview sent to Block).

Tests: `tests/smoke_dairy.gd` (step `smoke_dairy`, 73 checks, passes alone with `--only`).

Block chose warm then strain (question 2050 (a)) and press then age on the rack (question 2051 (a)), as built.

Left: Block's OK on the art, salt in cheese (2052) once salt exists, numbers after a playtest (2053), rennet if Block wants it.
