# 2026-12-25: a field guide that is easier to read and in a clearer order

Asked for by Block (2026-12-25): "the field guide needs to become easier to read, more user friendly, and more logically organized".
Pull request 872, branch `claude/project-thread-dft0aa`.

## What was wrong

- The list showed all 131 written pages at once, under chapters that had grown by accretion: smelting, furnaces and bronze were under Survival, farming and compost under Hunting and animals, mills and machines under Working the land, pigments and storage under Food and storage, and bug reports, updates and options inside Getting started.
- Pages were walls of paragraphs: a bold word at the start of a paragraph was the only heading, the generated tables' lines wrapped back under their bullet, lines were close together and up to about 105 characters long.
- Nothing told a player what a page was about before opening it.

## What changed

- `data/guide_layout.json`: fifteen written chapters in the order a player meets things, each with a line saying what it covers, and a line for each of the 132 pages.
  The pages stay where they were in `data/guide.json` and `data/guide/`, so the 25 or so open pull requests that edit those files don't conflict; a page the layout doesn't list (a new one) shows at the end of the chapter that takes its old chapter id.
- Every chapter is folded in the list but the one being read; a chapter's heading opens its contents page, which links each page with its line.
- A page opens with its line; a bold lead ending with "." or ":" becomes a heading on its own line; generated tables wrap under their text; four pixels more between lines; the reading column is 680 pixels wide at the base text size instead of 760.
- `GameData` checks the layout (a page listed that no guide page has, a page listed twice, a guide chapter taken twice).
- New check: `tests/smoke_guide_layout.gd`; `tests/smoke_guide.gd` updated for the new chapter name and the contents page before the first page.

## After Block's first look

Block, 2026-12-25: "The left side tabs need to be expandable and begin collapsed, order needs to be logical, pictures and diagrams are ideal, less massive blocks of text, and clear easy to understand info."

- The guide opens on a new Contents page (where to start, the guide's keys, every chapter with its line), and a fresh open folds every chapter.
- A paragraph over about 320 letters is shown as short paragraphs of a few sentences, cut between sentences; `data/guide.json` is unchanged by this.
- Question 87200 (a): seasons split into Seasons and air temperature, Weather, rain, wind and storms, and Snow and ice; traps into Traps and Fishing; pottery into Pottery and Pit firing; bees into Bees and honey and Kept hives and bee lore (137 written pages now).
- Six diagrams for wordy pages that had no picture (`tools/guide/guide_art13.py`, `assets/guide/`): weather, snow and ice, fishing, keeping a fire, mill power and storage; Block approved the previews (2026-12-25).
- `tests/smoke_guide_layout.gd` checks the Contents page, the folded fresh open, the paragraph cutting and the split pages.

## Tabs

Block, 2026-12-25: "We need 3-4 chapter tabs, such as guides, mechanics, blocks and items, as well as the tabs you just added."

- Four tabs over the list: Guides, Mechanics, Blocks and Items, each showing its own chapters; the chapter's `tab` is in `data/guide_layout.json`.
- Blocks: a generated page for every block type that isn't air or a half step, in seven folders (rock and ore, soil and ground, loose and broken, walls, roofs, doors and floors, beds).
- Fixed on the way: an item opened inside a folded folder wasn't drawn selected in the list.

## Open

- Question 87201: whether the split between Guides and Mechanics is right.

- Hunting (788), berry juice (732), where to find things (728, 870), sea life and river fish (Kyle's sea pull requests) are split once those pull requests merge.
