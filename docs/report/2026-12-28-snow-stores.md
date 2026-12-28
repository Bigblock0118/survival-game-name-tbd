# Snow-packed cold stores (2026-12-28)

Block answered question 4303: snow packed into a pit or cellar in winter keeps it near freezing, melting away over weeks with the outside warmth (pull request 1080).

What the player sees:
- While snow lies outside, right click a lined storage pit with empty hands or a wooden spade to pack a load in, or a box, basket or jar in a cellar.
- The store keeps near freezing and damp until the snow has melted; a full pit packed as winter ends lasts about into midsummer.
- In a cellar the snow cools every store in the room.
- The target box says how much snow is left and about how many days it has.
- A new "Packing stores with snow" page in the field guide.

How it works: `ColdStores` (`docs/design/snow-stores.md`); no new save version, since older saves simply have no snow.

Tested: `tests/smoke_cold_stores.gd`, with the store room, lifting, target hint and guide steps.

Open: questions 108002 and 108003 (`docs/questions/q108000-snow-stores.md`).
