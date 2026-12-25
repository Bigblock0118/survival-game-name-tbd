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

## Open

- Question 87200: split the longest pages (seasons and weather, traps, pottery, berry juice, bees, hunting) into shorter ones.
