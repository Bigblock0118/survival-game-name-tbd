# Settlements test version (2026-12-23)

Asked for by Block: "Let's begin a simple test version of settlements for the storage into copper, add more and refine as the next ages come in" (read as the Stone Age into copper).
He chose the slice on a card: band camps, people near players, the trade window.
Branch `claude/project-thread-e2juj7`.

## What was built

- Stone Age band camps from world generation, one in most 512 m regions, the first 130 to 320 m from the start: a fire pit with two whole camp lean-tos facing each other (`SettlementSites`).
- The bands' records on the host: people, seasonal goods from the seed, goodwill per player, copper goods once copper has been smelted (`Settlements`, `data/trade.json`).
- People drawn near players (up to six), walking between work spots by the clock, in hides and furs on the player body (`PeopleViews`), with a target box line (`PeopleHints`).
- The trade window with its balance bar (`TradePanel`), run on the host by `request_trade`, forwarded for co-op clients; records shared with clients.
- Field guide page "People and trade" (Getting started).
- `Camps` gained `stamp_lean_to` and `lean_to_fits` (split out of `stamp` and `_site`, same behaviour) so band camps reuse the camp lean-to.

## Save and generation

`SaveSystem.VERSION` 57 (main is at 55; 53, 54 and 56 are held by other open pull requests): band camps change generated chunks and add a generated fire pit per camp (last in its region), and the authority state has `"settlements"`.
`tests/golden/generation.txt` written again: three more entities in the test world's first 1024 m (three band camps), blocks changed by their lean-tos.

## Tests

`tests/smoke_settlements.gd` (step `smoke_settlements`): data checked, band camps placed and spaced with both lean-tos standing, records from the seed, seasonal and copper goods, worth by quality and need, balance and refusals, a trade through the authority with goodwill and its share, people coming out and going in, walks by the clock and the reach box, save and the co-op form, and the view drawing a person.
`tests/smoke_systems.gd` now expects `PeopleViews` among the system views (changed on purpose).
