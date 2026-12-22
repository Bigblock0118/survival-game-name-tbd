# M6 camp storage access and placement clarity — 2026-12-22

Agent: Codex. Block approved the storage directions in the chat (questions 2310–2317, recorded in PR 497). Scope: storage and its discovery, not fire balance or new crafting systems. Claude's handover is in PR 499.

## Changes
- Keep the existing 6-slot lidded bark box (3 birch bark, 2 root lashings; optional pitch) as an early camp store; surface the recipe in the first-day field guide. Existing baskets, big stores, racks and material piles remain the complementary systems.
- Wearable baskets auto-equip; aim at clear ground and use Tab → Set it down at Back. This is a source address on the existing host-authoritative placement request, not a new network request. Contents are preserved and failed placement leaves the inventory intact.
- Use one validation for storage placement and held/back-slot hints. Show the actual refusal instead of an available action on tall grass or an obstructed/invalid surface. Q still makes a loose item: feedback directs the player to placing and opening storage.
- Keep the existing pile layout and 36 kg limit. Shift+RMB bulk woodpile deposit is approved but deferred until fire PR 495 no longer overlaps the dispatcher; plain RMB should still deposit one and the shifted action should deposit what fits, using the existing stack and capacity rules.

## Q vs RMB audit and remaining design work
- Q / Ctrl+Q drop loose items / all matching carried items. Some physical processes take loose items as their starting point (such as splitting timber and retting nettles).
- RMB is contextual: ordinary craft stock can start a workpiece; E selects a recipe. Containers and other kits set up equipment; targeted stores take items; edible items may be eaten when not targeting a receiver. Clay and rubble also have a building use, so Shift+RMB selects the crafting path.
- Existing per-target actions in `TargetHints`, `WorkpieceHints` and `RightClick` are the basis for clearer guidance. The controls help and carrying guide now distinguish loose drops, contextual use and dual-use stock. No broader key remapping, dispatcher reordering, or changes to recipes in this PR.
- Next playtest: start with empty inventory, craft a bark box and wearable basket, place/pick up both, return with wood and stone, organize piles, shift-click to/from storage, and repeat as host and guest. Ask testers to explain the difference between Q, RMB and Shift+RMB without coaching. Check reconnect/reload with filled storage, and record any hint that disagrees with actual use. If confusion remains, review a consistent action vocabulary and whether to expose Q and RMB alternatives together before changing controls.

## Verification
Targeted smoke tests covered full worn-basket placement/refusal, contents, guest-player open/take-up, Q drops, occupied spaces and grass refusal/hint agreement (65 passed, 0 failed). Reviewed all nine changed storage target-hint golden lines; JSON keys, question numbers and diff whitespace checks passed.
The real-scene boot test reached and passed both new back-slot UI checks. Full boot/CI and real two-player playtest and visual verification remain required.

Follow-up: after PR 495 merged, PR 502 was updated to main. The first full CI exposed an inventory inspection with a null player camera; the button and first-wear tip now require a valid player, with a dedicated camera-less UI regression check.
