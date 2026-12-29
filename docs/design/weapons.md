# Weapons, shields and armour

First draft (asked for by Kyle, 2026-12-28; pull request 1084).
The plan is in `docs/roadmap/weapons.md`; open numbers and questions are in `docs/questions/q108400-weapons.md`.

## Where it lives

- `Weapons` (`scripts/gameplay/weapons.gd`): what a weapon adds to a strike: edge material, its own reach, stagger.
- `Guard` (`scripts/gameplay/guard.gd`): the raised shield and worn armour.
- The padded tunic and hide armour on the body are layers of the rigged people (`tunic_padded` and `armour_hide` in `tools/players/rig/people_shapes.py`, their looks in `PeopleClothes`; [character-look](character-look.md)).
- `Hunting` and `Thrust` still do the striking, throwing and shooting.
- Items are in `data/items/weapons.json`, icons and held models in `data/textures/weapons.json`, strikes in `data/tool_forms.json`, recipes in `data/recipes.json`, guide pages in `data/guide/weapons.json`, first-time tips in `data/tips/weapons.json`.
- Art is drawn by `tools/items/weapons_art.py`.
- Checks: `tests/smoke_weapons.gd`.

## Strikes

- A tool form or item has one `strike`: `swing` (seconds), `damage`, and optionally `blow_m`, `stagger_s` or `reach_m`.
- `blow_m` is the blow's own reach when it isn't the usual one: an axe, a knife, a dagger only close in, a sword a little further, a halberd further still.
  Aimed at an animal out of that reach, the blow is refused with "Too far away", and the swing isn't spent.
- `reach_m` makes the strike a thrust, as for every spear.
- The metal of the edge multiplies the damage (`hunting.edge_material` in `data/animals.json`): stone 1, copper 1.1, bronze 1.3, wrought iron 1.4.
  It is read from the stack in the hand, so it holds for every edged tool, thrown spears and blows on players too.
- `stagger_s`: a war club's or halberd's hit stops an animal where it stands for that long, if the blow took at least `hunting.stagger.min_share` of its full health.
  A player hit without a shield up can't start their next swing until it has passed.

## The metal weapons

- Spearhead, dagger blade, halberd blade and sword blade are cast in a carved stone or fired clay mould, hammered, ground and hafted like the metal knife and axe.
- The copper item becomes "Bronze ..." when cast in bronze (`by_material`), and is drawn in bronze.
- The sword's mould takes bronze only: a copper blade that long bends.
- A worn one is hammered keen again on wood or stone (`reedge_...`).

## Sling

- Shot like a bow (hold right click, let go to loose), with `sling_stone` as its ammunition.
- Its `shoot` block has its own `sure_share` and `far_chance`, so it is harder to aim far off than a bow.
- Sling stones come out of a natural bed of gravel as it is scooped (`quarried` on the item, `Salvage.quarry`).
  Gravel that has been tipped out gives none, so scooping and tipping the same gravel is no source of stones.

## Shield

- Held in the off-hand, so it goes with one-handed weapons only (`Hands`).
- Holding right click asks for it with `request_guard`; `players[pid]["guard"]` is what was asked, `Guard.is_up` whether it counts now.
- Right click keeps its usual work when the player aims at something that takes what they hold, holds something thrown or shot, or holds Shift.
- A raised shield takes its `stop` share of a blow that comes from within `arc_deg` in front, and wears for what it stopped.
- It is down for `guard.open_s` after the player's own blow, and the player walks at `guard.walk` of their pace behind it.
- Every hit on a player goes through `Guard.take(a, pid, dmg, from)`: animals' bites and other players' blows, throws and shots.
  Anything new that strikes a player calls it too.
- Knockback follows the damage that gets through.

## Armour

- `armour.stop` on a garment is its share of every blow, from any side, after the shield; all worn pieces add up to `guard.armour_most` at most.
- The padded tunic goes in the shirt slot and the hide armour in the jacket slot, so both can be worn.
- Armour wears for what it stops and falls to pieces when worn out.
- Both are clothing as well: warm, heavy, and a little slowing.
- Ordinary clothes stop nothing.

## Co-op

- The host decides every blow. `request_guard` is forwarded by `ReplicaAuthority`, and `players[pid]["guard"]` goes out with the player's state, so others see the shield raised.
- The network protocol went from 9 to 10 for the new request.

## How it is drawn

- One-sided heads face ahead of whoever holds them (Kyle, 2026-12-28: the halberd was carried with its blade pointing back at its bearer).
  `fp_head_turn` in `data/motions.json` lists each such tool's turn about its shaft, and `ActionMotions.turn_head` applies it in your own hands and, the other way round, in another player's.
  The baked chop turns an axe forward by itself, so that turn is taken back out for both (`unturn`, `_unturn_tp`).
  A new tool with its head on one side needs a line there.
- In first person the raised shield moves to `fp_guard` in `data/motions.json`, low enough to see over.
- On other players the shield is strapped to the left forearm, and `fp_guard.tp` bends the arm across the chest while it is up.
