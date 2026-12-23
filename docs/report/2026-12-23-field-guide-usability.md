# Field guide usability review (2026-12-23)

Asked for by Block, 2026-12-23: "can we make the handbook more user friendly".
The repository has no file called a handbook, so this review takes it to mean the in-game field guide (G, `GuidePanel` and `GuideBook`).
It looks at the guide the way a new player would use it: finding a page, getting from the world or a hint to the right page, reading a page, and moving between pages.
Nothing in the game changes until Block or Kyle answers the questions in `docs/questions/q3000-field-guide-usability.md`.

Measured on `main` at `ee7539b6` with a headless probe (not committed): every page's plain text, real searches through `GuideBook.search`, and the panel's size.

## What the guide holds now

- 1,005 pages: 102 written pages in 9 chapters, 362 recipe pages and 541 item pages generated from the data.
- Written pages: median 275 words; the longest are Food and nutrition (1,711 words with its tables), Fire (1,536) and Shafts, belts and machines (942).
- Generated pages: the Cordage item page is 970 words and the Grass twine recipe page 941, most of it one long list of everything cordage goes into.
- 66 of the 102 written pages have no picture, and 10 have no link to another page in their own text.
- The Recipes chapter is one flat list of 362 names, and Materials and tools one flat list of 541, both folded.

## Findings, most useful first

1. **Search misses what players type (question 3000).**
   Search needs each typed word to appear inside a title or the text, so it has no idea of words.
   "axes" finds 1 page, "knives" 0, "firestarter" 0, and "fier" only Furnaces.
   "bed" puts Barbed harpoon second, since "barbed" holds "bed".
   "how to make fire" puts "Break a fired pot into 3 potsherds" first, since "how" and "to" count as much as "fire".
   "axe" gives 271 results led by Axe haft, and most names show twice, once as a recipe and once as an item, with nothing to tell them apart.
   The line showing where the words matched only appears as a tooltip when the mouse rests on a result.
2. **G only opens a page from a workpiece (question 3001).**
   Pressing G while looking at a workpiece opens its recipe; looking at anything else (a plant, a tree, an animal, an item on the ground, a placed fire pit) G opens the guide wherever it was last.
   The crosshair box already knows what the thing is, so it is one key away from its page.
   The hints at the top right and the current goals don't link to pages either.
3. **Generated lists bury the page (question 3002).**
   Made by, Leads to and Also needed for list every recipe in full, so Cordage's Made by line names "Rawhide strip" eleven times, once per animal, and its uses run to about 60 recipes, with each fur garment listed once per fur.
4. **The window uses half the screen (question 3003).**
   The guide is the same 1,026 × 663 box at every screen size (scaled only by HUD size), with the page text in a 640 px column.
   On a 1920 × 1080 screen it covers about a third of the screen, and on Block's 21:9 screen less.
   A 1,500-word page in that column is a lot of scrolling.
5. **Moving around is Back only (question 3004).**
   A page doesn't say which chapter it's in, there is no next or previous page for reading a chapter in order, no Forward, no way to jump within a long page, and the list can't be moved through with the arrow keys (it never takes keyboard focus).
   The search box keeps its words after the guide closes, so the guide reopens filtered.
6. **900 generated pages in two flat lists (question 3005).**
   Opening Materials and tools gives 541 names in a row; the categories it is sorted by (raw materials, parts, tools...) aren't shown as folders.
   Recipes are in data order, not grouped by how they're made.
   A recipe and the item it makes are two pages with nearly the same title.
7. **Two separate help places (question 3006).**
   F1 shows the controls on its own pages, and the guide's search can't find them: a key turns up only where a written page happens to name it.
8. **Most pages have no picture (question 3007).**
   Pictures were added where Block approved previews (2026-12-17 and 2026-12-18); the long pages added since (bees, juicing, rope works, the kiln, storage, where to find things, first shelters) have none.

## Left out on purpose

- **Hiding pages until found:** every page of the guide stays open (decided by Block, `docs/roadmap/m6-progression-aids.md`); the journal is the "what I've found" view.
- **Splitting the Fire and machines pages, and trimming help text:** the wording review covers them (question 2710, pull request 524).
  This review doesn't change guide wording either, so its branches won't touch the lines pull request 524 changes.
- **Gamepad:** the game has no gamepad input yet, so the guide has none to follow.

## How the answers would be built

Each answered question becomes its own small pull request, in `GuidePanel`, `GuideBook` and `data/guide.json`, with checks in `tests/smoke_guide.gd`.
None of them changes save data.
A screenshot of the current guide and of a larger layout can be rendered for Block before question 3003 is built, if he wants one.

## Built from the answers (pull request 530)

- **Search (question 3000 a):** `GuideBook.find` cuts words to stems and matches word starts, skips filler words, tries `data/guide.json` "search_words", fixes a one-letter typo when that finds far more, and groups results (best match, guide pages, items, recipes) with the matching line under each.
  On the searches above: "axes" and "knives" find the axe and knife pages, "bed" no longer finds Barbed harpoon, "how to make fire" opens Fire first, "firestarter" finds the fire drill, "fier" shows results for "fire", and "coop" finds the Co-op page.
  A search takes 1 to 6 ms; building the index behind the loading screen went from 3.5 s to 3.9 s on this machine.
- **G (question 3001 a):** `GuideTarget.page` picks the page for whatever the crosshair is on; F1 and the Reading the screen page say so.
- **Window (question 3003 a):** the guide fills 85% of the screen, with the page text kept to 760 px times the text size and spare width either side of it.
- **Lists (question 3002 a):** Cordage's page went from about 970 words to under half that as shown: the eleven rawhide strips read "Rawhide strip (11 ways: beaver, fox...)", the fur garments one entry each, and each list stops after 8 entries with "and N more".
- **Moving around (question 3004 a):** chapter line, Previous and Next, "On this page", Forward, mouse buttons, Alt+arrows, Up and Down, search cleared on close.
- **Folders (question 3005 a):** recipes in 15 folders (Knapping, Carving, Weaving, Spinning, Pottery, Metalworking, eight "Hand work" folders by what is made, Repairs), items in 10 by category, A to Z inside each.
- **Controls (question 3006 a):** a Controls chapter made from F1's pages, so "emote", "minimap" and "sneak" find the keys; a table cell's end now counts as a space for search, so words in neighbouring cells no longer run together.
- **Pictures (question 3007 a):** six new pictures, previewed and approved by Block, on the pages for where to find things, first shelters, the kiln and lime, rope works, bees, and berry juice; drawn by `tools/guide/guide_art12.py` (run through `guide_art.py`), in the same ink-on-parchment style and with no numbers with units.

