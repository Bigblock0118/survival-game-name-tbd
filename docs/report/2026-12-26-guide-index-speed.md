# The field guide's search index stops making slow frames

The `walk frame times` check failed on `main` on 2026-12-26 (High: 11 frames over 100 ms, limit 6) and on open pull requests (pull request 863, Low with 2 threads: 14).
The biggest part of most of those frames was `field guide search index`.
Block's coordinator asked for the fix ahead of the open drafts, since a red walk check blocks every merge.

## The cause

- The guide panel builds the search index in the background from the start of a world (`GuidePanel._process`), and `GuideBook.index_some` builds at least one page a call whatever that page costs.
- An item page asked about a dozen questions by reading through every recipe or every item: which recipes make it, start from it or take it as a part, which recipes it is the tool for, what cooks, boils or fires into it, which tools shoot it, which written pages name it or one of its recipes, and the same again inside the best-materials lines.
- So a page's cost grew with items times recipes.
  With the packs merged on 2026-12-26 (720 items, 441 recipes, 1,434 pages) the fur clothing pages took 45 to 70 ms each and all pages took 6.1 s, on the cloud machine the tests run on; that morning it was 4.3 s for 1,313 pages.
  A GitHub runner on a slow day is about three times slower, which puts dozens of pages over 100 ms.

## The fix

- `DataLookups` (`scripts/data/data_lookups.gd`) builds the look-ups the other way round once: recipes that make, start from, use or touch an item, recipes by the tool action they need, items by what they cook, boil or fire into and by the ammunition they shoot, and the written pages that name an item or a recipe.
- The tables are kept in `Engine` metadata and dropped when the loaded recipes, items or guide chapters are no longer the same tables or change size (a mod reload makes new ones).
  They are built behind the loading screen with the material rankings (`MaterialAdvice.warm`): about 12 ms together.
- `GuideBook`, `ItemUses` and `MaterialAdvice` read them, and so do `GameData.recipes_making` and `recipes_for_input` (which hand back a copy, as callers may change their list); the crosshair hints and the crafting choices ask those every frame, so they are cheaper too.
- Each list is in the data's own order (recipes in file order, pages in reading order), and a page's own tests on each recipe are unchanged, so every page reads as it did.
  The way a written page counts as naming an item is kept exactly: the first `{item:...}` token in a line that starts with the id must be the id itself (`DataLookups.named_in`).

## Measured

On the cloud machine, every page's title and plain text read once, as the index does:

| | Before (main 19d643d28) | After |
| --- | --- | --- |
| All 1,434 pages | 6,103 ms | 561 ms |
| Pages over 1.5 ms (the index's share of a frame) | 1,172 | 60 |
| Pages over 10 ms | 55 | 0 once warmed |
| Slowest item page | 68.5 ms | 3 ms |
| "Choosing materials" page, first read | 333 ms | 31 ms, and 3 ms once the rankings are warmed as the loading screen does |
| Item pages, mean | 6.61 ms | 0.31 ms |

- The walk test on this branch: High 1 frame over 100 ms (animal spawning, not the guide), Low with 2 threads 0; no slow frame names the search index.
- Every page reads the same: a dump of each page's title, text (full and short lists), plain text, pictures and summary, in metric and US units, and of each item's and recipe's helper answers, is byte for byte the same before and after (109,004 lines).

## Checks

- New found step `tests/smoke_guide_page_cost.gd`: every table against a plain read through the data for every item (9,360 questions), the token rule, that a caller's copy is its own, that a changed recipe list drops the tables, that no page takes more than 25 ms to index (the best of two tries) and that all pages take under 4 s.
  The two limits are test limits, about eight times what was measured, so a slow runner passes and a page that reads through the data again fails.
- No save version change, no data change, no player-facing text change.

## Left as it is

- The index still builds at least one page a frame even with no frame budget left; with the slowest page at a few milliseconds that is no longer a hitch.
- A block page still reads through every item for the tools that work it (about 1 ms a page).
