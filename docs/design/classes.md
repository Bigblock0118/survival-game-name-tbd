# Classes (trades)

Asked for by Block (2026-12-23): "a class system to the character creation that gives buffs and debuffs depending class/occupation, all classes should be playable solo and have unique designs".
Block chose seven classes with later-age trades kept for later, a skill head start with small traits, and each class's own starting clothes and face mark (decision cards, 2026-12-23), then approved the seven as listed ("Build as listed"); Block then chose to add the later-age Smith, Miller and Carpenter now, open from the start, and approved them as listed (question 3212).
Questions: `docs/questions/q3210-classes.md`.

## What a class is

- Chosen on the character creator with the look, once per world, and locked with it (`PlayerLook.request` calls `Classes.choose`; question 3201).
- Kept in `players[pid]["class"]` (saved with the player and sent to co-op clients with the player dict); the creator's last class is kept in the settings file with the look (`PlayerLook.set_profile`).
  A player with no class (a save from before classes) is a wanderer.
- No class locks a recipe, tool or system: every class can make everything and live alone.
- A class:
  - starts two kinds of work at `head_start_xp` (100) skill points, about a third of the way up (`Skills`; level = 100 × xp / (xp + 200));
  - changes a few numbers by 10 to 15%: one or two strengths and one weakness (`traits` in `data/classes.json`, read with `Classes.mult(a, pid, key)`, 1 when the class has no such trait);
  - dresses the player in its own rough tunic (`shirt`, a `starting` item with `"class"`, as warm as the rough fibre tunic and not craftable) and face paint (`paint`, a pattern in `PlayerFace.PAINTS`).
- The hands start empty, as for every new character.

## The classes

| Class | Head start | Strengths | Weakness | Tunic | Paint |
|---|---|---|---|---|---|
| Wanderer | none | none | none | rough fibre tunic | faint ash smudge on the cheeks |
| Hunter | hide work, carving | throws and shots hit 10% more often; animals notice you 10% later | hunger 10% faster | hide tunic, fur collar | red ochre cheek stripes |
| Forager | weaving, spinning | picking plants gives 15% more; food poisoning 15% milder | throws and shots hit 10% less often | bast tunic, grass cape | yellow ochre dots |
| Toolmaker | knapping, carving | tools wear 10% slower | carries 10% less before slowing | fibre tunic, leather apron | charcoal marks on the brow |
| Firekeeper | hewing, splitting | 15% fewer fire drill strokes; 15% more warmth from a fire | thirst 10% faster | soot-dark tunic, hide mantle | charcoal and chalk bands |
| Herder | spinning, hide work | goats, sheep and other herd animals take fright 15% later | 10% more fire drill strokes | fibre tunic, open fleece vest | chalk cheek bands |
| Potter | pottery, assembly | pots crack 15% less often in the firing | melee hits do 10% less damage | clay-stained tunic and apron | red ochre across the brow |
| Smith | metalworking, mining | castings come out 10% better | hunger 10% faster | soot-dark tunic, heavy leather apron | charcoal smears on the cheeks |
| Miller | weaving, assembly | threshing floor, crushing stone and quern work 15% quicker | melee hits do 10% less damage | pale flour-dusted tunic and apron | chalk dust on brow and cheeks |
| Carpenter | hewing, carving | carries 10% more before slowing | thirst 10% faster | fibre tunic, leather strap and tool pouch | yellow ochre on chin and cheeks |

## Where each trait is read

- `throw_hit`: `Hunting._fly`, the hit chance of a throw or shot (capped at 1).
- `melee`: `Hunting.land_strike`, the damage of a melee hit.
- `notice`: `AnimalSenses.alarm_distance`, every animal; `herd_notice` there too, for the species `Herding.herded` lists.
- `hunger`: `PlayerSurvival`, multiplied into the energy burn beside the Jimbo debuff; `thirst`: the water drain (`ctx["drain_mult"]` in `Survival`).
- `forage`: `Gathering._gather`, a fresh pick's counts (`Classes.scaled_count`, the part left over by a roll seeded from the plant, the minute and the player).
- `poison`: `FoodPoisoning.shrugs_off`, called by `FoodPoisoning.start`: `vitals["class_poison"]` is the share of poisonings that take hold, so a forager shrugs off 15% of them altogether and the rest come at full strength (Block, question 3211); each poisoning rolls once, in order (`ill_rolls`).
- `tool_wear`: `GameAuthority._wear_held`, the wear of the held tool.
- `carry`: `GameAuthority.load_speed_factor`, the load counted as heavier for a weaker carrier.
- `drill`: `Fires`, the strokes a fire drill needs.
- `fire_warmth`: the fire warmth source in `GameAuthority`.
- `cast_q`: `Smelting.pour`, the cast's quality.
- `pound_speed`: `Pounding.swing_seconds` and its rate check, every step on the threshing floor, crushing stone and quern.
- `firing_crack`: a piece set into a firing pit or kiln by a potter carries `crack_mult`, read by `Pottery.crack_chance`.
- Track reading (hunter class, Block question 3553 (c), pull request 1039): checked directly via `Footprints.is_hunter(a, pid)` (`Classes.of(a.players[pid]) == "hunter"`), not `data/classes.json`, so the existing trade trait balance is unchanged. Hunters read older prints (`hunter_life_mult`), see them further out (`hunter_view_m`), get exact hour ages, and see estimated group counts. See `docs/design/footprints.md`.

## Clothes, death and older saves

- `Inventory.starting_clothes` skips the class tunics, so a new inventory starts in the rough fibre tunic; `Classes.refit` swaps a starting tunic for the class's own when the class is chosen and after waking from death.
  A tunic you made is never swapped.
- Starting items are kept on death (`PlayerSurvival`), so the class tunic stays with the player.
- The tunics are drawn by `ClassClothes` on `PlayerModel`'s tunic with one piece of the trade on top; icons are the rough fibre tunic's recoloured (`/mnt/project-files/previews/player/classes/class_icons.py`).
- The paint is thin boxes on the face (`PlayerFace.build_paint`), checked with every beard by the head face test in `tests/smoke_player_look.gd`.

## Tests

`tests/smoke_classes.gd` (`smoke_classes`): the data, choosing and locking, the head start, the tunic on choosing and after death, the creator's lines and buttons, the traits where they are read, the tunics and paint on the model.
