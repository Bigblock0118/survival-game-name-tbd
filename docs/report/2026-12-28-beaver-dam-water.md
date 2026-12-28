# Beaver ponds held by their dams (2026-12-28)

Block reported from test build 6: "beaver dams make the water spread", with a screenshot of water standing in raised, square-edged sheets at several heights round a beaver dam, some of it past the dam's end and in notches of the bank.

## Cause

- A beaver pond stands one block over its stream, flush with the dam's top.
- `Dams.flood` treated a half-height block at the pond's height (a bank's half-height top) as a wall, so the pond counted as held.
- `WaterFlow` fills the open upper half of such a block from water beside it, and from there the next half block along the bank, so the pond's water ran along the bank, round the end of the dam (whose site search stopped at the first bank column as high as the dam's top, half-height or not) and on downstream.
  There it stood as a slab a layer above the stream below the dam.
- In the smoke test's world every beaver pond did this: 12 to 38 water cells per dam outside the pond, several of them below the dam.

## Fix

- `Dams._open` counts the open upper cells of a part block at the flood's height (a half-height block, a block dug down to half height) as open, and `Dams._floored` lets its solid lower half hold the water up; `Dams._fill` fills those cells as part of the pool, and draining takes them back as before (`_drain_fed`).
- `BeaverDams._site_at` runs the dam on over a half-height bank top at the dam's height and packs a dam block into it (`BeaverDams.bank_holds`, also used by `_holds`), so the dam reaches whole ground on both sides; `stamp` replaces that dry half block.
- A player's dam is judged the same way: a half-height bank at the pool's height no longer counts as closing the channel.

## Tests

- `tests/smoke_beaver_dams.gd`: a dam reaching a half-height bank top is packed into it, and after water has run along the banks no pond water stands at the pond's height below any dam.
- The check that pond water in the bank's half blocks stays on load now also counts the half blocks the pond filled itself.

## Save version

What the seed generates changes (beaver dam blocks), so the branch bumps `SaveSystem.VERSION` and rewrites `tests/golden/generation.txt` in its last merge of main.
