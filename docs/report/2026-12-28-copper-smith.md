# The copper village smith (2026-12-28)

Agent: Claude Code. Owner: Block.
Plan: `docs/roadmap/traders-and-smiths.md`, design: `docs/design/settlements.md` ("The copper smith"), questions 107001 to 107003 (answered by Block) and 107005 (numbers, as built until a playtest).

## What is new

- Once anyone has smelted copper, the nearest band camp 500 to 1,000 blocks away gains a copper smith and a smithy: a thatched shed with a furnace, bellows, a stone anvil and a basket of charcoal.
- E on the smith opens the trade window with the smith's work at the top: eight copper tools cast from the player's own copper, and any worn or poor copper tool mended.
- The work is paid for in goods on the balance bar; the piece is handed over on E once its hours have passed.
- People at other camps say where the smith works, and the tips box points a player with a worn copper tool to one.
- The furnace, bellows, anvil and basket can't be used or taken while the smith is there; taking the shed apart is theft.
- In co-op the host runs orders (`request_smith_order`), one at a time for each player.

## Save format

No change to the version: the smithy and the orders are new keys in the bands' records, and an older save has none.

## How it was tested

`tests/smoke_smith.gd`: which camp, the shed's pieces and what holds them, things that can't be carried off, casting, mending, the window, saving, theft and the smith leaving.
'''
