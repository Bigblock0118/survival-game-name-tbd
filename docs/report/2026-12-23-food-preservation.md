# Broth keeping, salted cheese and liquid conservation (Block, Q450, Q2052)

First draft on branch `codex/food-preservation` (pull request 600); next review and the Stone Age playtest.
Block asked Codex to keep developing approved systems while the playtest waits (2026-12-23).

- Broth uses the existing temperature-based liquid aging pass: 48 game hours at the 10 °C spoilage reference, faster warm, slower cool.
  Reboiling before the broth goes off resets the age; spoiled broth is no longer drinkable and keeps its volume until poured out.
  This uses the existing optional `dairy_h` field, so pouring carries age by litres and the existing co-op inventory/entity updates report changed kinds and keeping warnings.
  The dropped-item pass ages filled containers too; no separate scan of distant items.
- Young cheese must be salted through the existing right-click salting action and at the existing food salt rate before it hardens on a rack.
  Smoking remains available without salt, and all three approved cheese keeping times and the hardening and smoking times stay unchanged (Q2053).
  The rack and salting hints explain the requirement.
- A leak spills dissolved content proportionally, not just water; an emptied container forgets its old liquid, dissolved amounts and ages.
  Evaporation during boiling still concentrates the contents.
  Closed containers or ones without enough space for a whole portion are not rendered-fat melt destinations.
- Guide and item descriptions updated; no new assets, generated land, request methods or save version change.

## Verification

Godot 4.8 headless targeted smoke steps `smoke_guide,smoke_racks,smoke_liquids_paint,smoke_stews,smoke_dairy,smoke_salt_springs,smoke_salting,smoke_no_free_items`: 356 passed, 0 failed.
The first combined run exposed two test setup issues: the dropped clay pot was not sealed, and the basket strainer could auto-equip on the back.
The test now isolates the intended liquid aging with a sealed pot and explicitly selects a held basket.
The changed cheese check intentionally replaces unsalted hardening with salt-required hardening, following Q2052.
The JSON duplicate-key check and question number check found no new problems.
Headless boot test including the benchmark: 0 failed, 0 script errors.
Full CI and the manual Stone Age playtest remain outstanding.

## Handoff

Keep the rendered-fat setting decision (Q451) separate, including fractional volumes left after lamp filling.
No changes to the open interaction, animation, building conservation, biome, or bronze branches.
