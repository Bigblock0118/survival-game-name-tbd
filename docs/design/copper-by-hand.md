# Copper and bronze: worked by hand

First draft on main (pull request 1196), part of [hands-on crafting](../roadmap/hands-on-crafting.md).
The plan was approved by Block on a card ("Build it as planned", 2026-12-28).
This is an early draft that may change; a branch that changes it updates this file.
It covers 37 crafts, listed in `data/hand_moves/metal.json`: the 13 hafted tools and the chisel, 11 things made from a lump, bar or sheet, and 12 re-edgings.
Metal worked hot on the anvil has its own hand smithing and is not part of this.

## What the player does

They are worked like [stone and bone](stone-and-bone.md): hold left click and go from mark to mark.

| Work | Crafts | What the player sees | What can come out worse |
|---|---|---|---|
| Hammer an edge | every cast tool, the copper blade, all re-edging | the edge is dark and thick, and turns thin and even behind the gold mark | a skipped place stays blunt |
| Rub it bright | axe, hammer, adze, blades, chisel, awls | the hammered edge turns pale and bright | a skipped place stays dull |
| Hammer or roll it out | awls, hooks, beads, blade, nails, rivets, wire, the pot | the lump or bar grows longer or flatter under each blow | a skipped place stays thick |
| Cut, bend, break out, punch | nails, rivets, beads, wire, hooks, hinge straps, the pot, the socketed axe's clay core | pieces part, bend round or show a hole at each mark | nothing |
| Slot the haft, seat the head | the hafted tools | shavings fall, then the haft slides home through the head | nothing |
| Dab warm pitch (optional) | axe, adze, halberd, blades, sickle | dark pitch along the joint | a skipped place stays bare |
| Wind the cordage | the hafted tools | one turn a mark | a skipped turn sits loose |

- **On the ground, then in the hands:** the 13 hafted tools are hammered and rubbed on the ground; the head then comes back ready to haft and is joined to its haft in the hands, holding R ([crafting](crafting.md)).
  The piece held up keeps the bright edge made on the ground (`HandAssembly.moving_piece` counts those stages as worked).
- **Brittle copper** is counted in blows as before (`ColdWork`); aiming changes nothing about it, and annealing stays its own action.
- **Colour:** a piece is drawn in its own metal's colour, so a bar, a lump and a hafted axe are the same copper, and a bronze casting is bronze (`MetalWork.src_color`).
- **Re-edging** costs the quality the recipe says, and a little more for each place left blunt (`Crafting.repair_loss`).

## How it is built

- `MetalWork` (`scripts/entities/metal_work.gd`): what the metal looks change: `reshape` (the piece becomes the stage's `form`, or only the parts it `takes`), `thin`, `bright`, `coat`, `holes` and `wind` (the `form`'s bands go on one a mark).
- `PieceMoveModels` lays the stages out and draws them, as for stone; an optional stage that was passed over isn't drawn (`HandMoveModels._worked`).
- `HandJoinView` scales the piece to its width when it is held up in both hands, and holds it higher, clear of the crosshair box.
- Looks only: the steps, times, tools, uses and what comes out are the recipe's, and saves are unchanged.

## Adding one

As in [stone and bone](stone-and-bone.md), in `data/hand_moves/metal.json`; a part of a form can come in at a stage (`from`) and go at one (`until`), which is how a haft lies beside its head first and is on it later.
Tests: `tests/smoke_metal_moves.gd` for the rules, `tests/smoke_hand_moves.gd` for aiming at every place.
