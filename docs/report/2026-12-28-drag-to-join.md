# Drag one part onto another to join them (2026-12-28)

Asked for by Block; pull request 1192, the second part of [craft cues](../design/craft-cues.md).

## What changed

In the inventory, dragging one part onto the part it joins puts one in each hand and closes the screen, and holding R joins them.
An axe head dragged onto a haft, or a haft onto a head, works the same way; the gamepad's carry and drop does too.
An item already in the off-hand that is neither part moves to a free slot first.
When the two can't be joined yet, the game says why and the items move as they normally would.
Right click still splits a stack.
The join cue now also reads "Join the two" when both hands already hold a pair that is ready.

## How it works

`JoinPartner` (`scripts/gameplay/join_partner.gd`) finds the pair and moves the parts.
The move goes through `GameAuthority.request_join_parts`, which `ReplicaAuthority` forwards to the host in co-op.
A first-time tip (`slot_join`) and the field guide's "In your two hands" paragraph say how to do it.
The save format does not change.

## Tested

`tests/smoke_craft_cues.gd` checks the reason given with something missing, both drag directions, an occupied off-hand, a full hotbar and two parts that don't join.
The picture was made in a cloud container with software rendering, so it shows layout, not the game's real light.
Dragging with a mouse and a real gamepad has not been tried by a person.
