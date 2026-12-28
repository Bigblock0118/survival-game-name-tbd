# First-time tips for added content (2026-12-28)

Block asked: "make sure tips and hints follow through all added content".

## What was wrong

The next-step hint ladder ends at the first bronze tools, and most systems added since had a field guide page and target-box lines but nothing that ever told a player about them in play.

## What this adds

- A one-line tip the first time the player carries, looks at or feels something new (`FirstTips`, `docs/design/progression-hints.md`).
- 160 tips covering the field guide's 185 pages; the other 25 pages are listed with why they need none.
- A smoke check that fails when a guide page has neither, so a new feature has to bring its own tip.
- The same as a rule in `CLAUDE.md` and the `add-item` skill.

## Choices made while building

- Each tip shows once and then never again.
  The coordinating Claude session picked this for now; Block and Kyle can change it.

## Next step

- Features still in open pull requests add their own `data/tips/<feature>.json` once this merges.
  Until then such a file does nothing.
