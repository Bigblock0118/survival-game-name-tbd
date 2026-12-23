# Questions 3000 to 3009: making the field guide easier to use

Raised by the field guide usability review (asked for by Block, 2026-12-23: "can we make the handbook more user friendly"; report `docs/report/2026-12-23-field-guide-usability.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3000. **Should search find what players type?** Answered (Block, 2026-12-23): (a).
      Search now needs each word inside a title or the text: "axes", "knives" and "firestarter" find nothing useful, "bed" finds Barbed harpoon, filler words like "how" and "to" push the right page down, and a recipe and its item show as two results with the same name.
      Options:
      (a) Match whole words and their starts, accept plurals and common endings (axes, knives, berries, tanning), skip filler words, add a short list of other words in `data/guide.json` (firestarter to fire drill, house to shelter, string to cord), try one-letter typos when nothing matches, and show results in groups (Guide pages, then Items, then Recipes) with the matching line under each (recommended).
      (b) The same without the other-words list and the typo try.
      (c) Leave search as it is.
3001. **Should G open the page for what you're looking at?** Answered (Block, 2026-12-23): (a).
      G opens a recipe page only when aimed at a workpiece; aimed at a plant, tree, animal, item on the ground or placed thing it opens the guide wherever it was last.
      Options:
      (a) G opens the page for whatever the crosshair box names (item, plant, animal, placed thing, block), and the guide where it was when nothing is aimed at; F1 and the Reading the screen page say so (recommended).
      (b) The same, plus a "G: field guide" line in the crosshair box.
      (c) Leave it.
3002. **Should the long generated lists be shortened?** Answered (Block, 2026-12-23): (a).
      Made by, Leads to and Also needed for list every recipe in full: Cordage is made by "Rawhide strip" eleven times and goes into about 60 recipes.
      Options:
      (a) Join variants into one entry ("Rawhide strip, from any of 11 rawhides"; "Fur cloak: wolf, beaver, fox, bear or sheepskin") and show the first 8, with "and N more" that opens the rest (recommended).
      (b) Only show the first 8 with "and N more".
      (c) Leave them.
3003. **Should the guide window be bigger?** Answered (Block, 2026-12-23): (a).
      It is a 1,026 × 663 box at every screen size (scaled by HUD size), with the page in a 640 px column.
      Options:
      (a) Fill most of the screen (about 85% of its width and height), with the page text kept to a comfortable reading width and the list wider (recommended).
      (b) Keep the size, with a button that switches to full screen.
      (c) Leave it.
3004. **Should it be easier to move around the guide?** Answered (Block, 2026-12-23): (a).
      There is only Back: no chapter name on a page, no next page, no Forward, no jump within a long page, no arrow keys, and the search stays filled in after closing.
      Options:
      (a) Show the chapter above the page title, add Previous and Next page buttons in reading order, an "On this page" line of links to a long page's sections, Forward beside Back, the mouse's back and forward buttons and Alt+Left and Alt+Right, Up and Down through the list and search results, and clear the search when the guide closes (recommended).
      (b) Only the chapter name and Previous and Next.
      (c) Leave it.
3005. **How should the 900 generated pages be listed?** Answered (Block, 2026-12-23): (a).
      Materials and tools is one list of 541 names and Recipes one of 362; a recipe and the item it makes are two pages.
      Options:
      (a) Fold Materials and tools into folders by category (raw materials, parts, tools, containers, clothing, food...) and Recipes into folders by how they're made (knapping, carving, hand work and assembly, weaving, coiling...) (recommended: small, and links keep working).
      (b) Put each item's recipes on the item's own page under "Ways to make it" and drop the Recipes chapter, so one page answers "how do I make a stone knife" (a bigger change: every recipe link in the guide, journal and crafting list has to point to the item).
      (c) Leave them.
3006. **Should the controls be in the guide?** Answered (Block, 2026-12-23): (a).
      F1 shows the controls on its own pages, which the guide's search can't find.
      Options:
      (a) Add a Controls chapter to the guide made from the same text, so search finds keys, and keep F1 as it is (recommended).
      (b) Move the controls into the guide and make F1 open the guide on that chapter.
      (c) Leave them apart.
3007. **Should more pages get pictures?** Answered (Block, 2026-12-23): (a).
      66 of the 102 written pages have none, among them long pages added since the last pictures (bees, juicing, rope works, the kiln, storage, where to find things, first shelters).
      Options:
      (a) Draw a preview batch for the most-used pages without a picture, shown to Block before any goes in (recommended).
      (b) Leave pictures to each system's own pull request.
