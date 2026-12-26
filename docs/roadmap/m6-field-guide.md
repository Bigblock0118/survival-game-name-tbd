# Field guide update (asked for by Block, playtest notes 2026-12-17, item 3)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block's notes: players needed the guidebook constantly, and it didn't match the game.
It should cover all current content, with a search function and images that show mechanics.
Contextual hints and "Leads to" lines in the craft panel are a separate item (2); the guide stays the deeper reference.

- **Block pictures**, first draft on main (pull request 932). The open page shows a textured cube or a placed piece icon. [Twenty examples](../previews/guide-blocks.png).

- **Built (branch `claude/project-thread-1penst`):**
  - **Content:** written pages for every built system.
  - First draft on main (pull request 696, Codex): start screen, options and character pages, with boiling tables in the chosen units.
    New chapters: Food and storage (wild foods, bees, acorns and flour, drying and smoking, storage, raiders), Hunting and animals (animals, hunting, butchery, traps), Building (basics and support, walls and doors, beams, roofs, rooms and shelter, cellars, smokehouses, torches and lamps), Maps and Playing together (co-op).
    New pages in the old chapters: hands, belt and pouch; where to find things; weaving; heads, handles and glue; bone and antler; bows; hide work; swimming; wild plants; tall grass; trails; clothing.
    Your first day, the HUD, timed jobs, digging, carrying, food, spoilage, water and death were rewritten to match the game; shelter is no longer "planned".
  - **Generated tables** (`{auto:...}`, numbers from the data files): wild plants and what they give, animals with their ground and hours, traps and what they catch, shelter classes and their warmth, torch and lamp burn times, map tiers.
  - **Search:** every word must match (title or text), results are one list ranked best first (titles, then written pages, then how often the words appear), each with its chapter and the matching line as a tooltip.
    Enter opens the best one, Ctrl+F or / jumps to the box, and the words are highlighted on the open page.
    The text of every page is indexed once per units setting (`GuideBook._index`).
  - **Pictures:** `{img:NAME}` in a page draws `res://assets/guide/NAME.png` across it; GameData refuses a missing file.
    F1 help gained a page for hunting, traps, bees, storage and weaving.
- **Pictures (Block approved preview v1, 2026-12-17):** felling, shelter classes and hide work are on their pages (`assets/guide/`, drawn by `tools/guide/guide_art.py`: PIL, ink on parchment, no numbers with units).
  The smokehouse page uses Block's own cutaway plate instead of the generated one.
  Preview v2 (asked for by Block, 2026-12-18: the guide must cover everything added and each topic must have the pictures it needs): digging, knapping, fire stages, beams and rafters, roof corners, weaving, pottery, pit trap, cellar, kept-animal pen, the seasons, blood trails, half steps and stump marks (`tools/guide/guide_art2.py`), with new pages for kept animals, reading the world (I key, journal, clues) and the wider land, and roof corners, half steps, teaching and ground stone added to their pages.
  Preview v3 (approved by Block, 2026-12-18): healing plants (yarrow, plantain, sphagnum, willow) on the remedies page and carrying water (bucket, waterskin, trough, pouring) on the water page (`tools/guide/guide_art3.py`). and tapping a birch (spout, hanging container, boiling down) on the birch sap page.
  Next: copper panning once its PR lands; any new system's PR adds its own guide page.

- **Item uses with guide links (asked for by Block, 2026-12-18: "inventory description of items should give information about uses with links to guide pages that correspond").
  Built (first draft, branch `claude/item-uses-links`):** hovering an item in the inventory shows, under its stats, what it's for (the tool verbs and how to use it, else the first field guide sentence that names it), the recipes it goes into (up to five, then "and N more") and the written guide pages that name it (up to four, planned systems left out) plus its own item page, all as gold links (`ItemUses`, `scripts/data/item_uses.gd`; a `RichTextLabel` under the details in `InventoryPanel`).
  A click opens the field guide on that page, and closing the guide goes back to the inventory.
  The guide's own item page ends with a "Read more" line linking the same written pages.
  Checks in `tests/smoke_item_uses.gd`.

- **Usability review (asked for by Block, 2026-12-23: "can we make the handbook more user friendly"):** findings in `docs/report/2026-12-23-field-guide-usability.md`, choices in questions 3000 to 3007 (`docs/questions/q3000-field-guide-usability.md`).
  - **Decided (Block, 2026-12-23, question 3000 a):** search matches whole words and their starts, takes plurals and common endings, skips filler words, knows a short list of other words (`data/guide.json` "search_words"), tries one-letter typos when nothing matches, and shows results grouped (best match, guide pages, items, recipes) with the matching line under each.
  - **Decided (Block, 2026-12-23, question 3001 a):** G opens the page for whatever the crosshair box names, and the guide where it was when nothing is aimed at.
  - **Decided (Block, 2026-12-23, question 3003 a):** the guide fills most of the screen, with the page text kept to a comfortable reading width.
    Fixed after Block's Stone Age playtest (2026-12-24, ultrawide): the list and page now fill the guide's height instead of a strip at the top that cut pictures off (on main, pull request 843).
  - **Decided (Block, 2026-12-23, question 3002 a):** recipes sharing a name are joined into one entry named by what sets each apart, and a long list shows its first 8 entries with "and N more" that opens the rest.
  - **Decided (Block, 2026-12-23, question 3004 a):** the chapter above the page title, Previous and Next pages in reading order, "On this page" links to a long page's sections, Forward beside Back, the mouse's back and forward buttons and Alt+Left and Alt+Right, Up and Down through the list and search results, and the search cleared when the guide closes.
  - **Decided (Block, 2026-12-23, question 3005 a):** Materials and tools in folders by category, Recipes in folders by how they're made (the large hand work and assembly group split by what it makes), each folder A to Z.
  - **Decided (Block, 2026-12-23, question 3006 a):** a Controls chapter in the guide made from F1's pages, so search finds keys; F1 stays as it is.
  - **Decided (Block, 2026-12-23, question 3007 a):** a batch of preview pictures for the most-used pages without one, shown to Block before any goes in.
  - Block approved the six previews (2026-12-23): where to find things, first shelters, the kiln and lime, rope works, bees, and berry juice (`tools/guide/guide_art12.py`).
  - First draft of all eight on main (pull request 530; `GuideBook.find`, `link_list`, `chapters` folders and the Controls chapter, `GuideTarget`, `GuidePanel.fit_screen` and its navigation, the six pictures, checks in `tests/smoke_guide.gd`).

- **Easier to read and in a clearer order (asked for by Block, 2026-12-25: "the field guide needs to become easier to read, more user friendly, and more logically organized"):** first draft on main (pull request 872).
  Built: the written chapters rearranged in the order a player meets things from one layout file (`data/guide_layout.json`), so `data/guide.json` isn't rewritten; every chapter but the one being read folded in the list, with a contents page that says in a line what each page is for; pages open with that line, standalone bold leads shown as headings, generated tables as lists that wrap under their text, more space between lines and a narrower reading column.
  After Block saw the first pictures (2026-12-25: "The left side tabs need to be expandable and begin collapsed, order needs to be logical, pictures and diagrams are ideal, less massive blocks of text, and clear easy to understand info."): the guide opens on a new Contents page with every chapter folded, long paragraphs are shown as short ones, and the seasons, traps, pottery and bees pages are split (question 87200).
  Six new diagrams on the weather, snow and ice, fishing, keeping a fire, mill power and storage pages (`tools/guide/guide_art13.py`; previews approved by Block, 2026-12-25).
  Then, from Block (2026-12-25: "We need 3-4 chapter tabs, such as guides, mechanics, blocks and items, as well as the tabs you just added"): Guides, Mechanics, Blocks and Items tabs over the list, and a generated page for every block under Blocks; question 87201 asks whether the Guides and Mechanics split is right.
  Next: the hunting, berry juice, where-to-find, sea life and river fish pages are split once their open pull requests merge.

- **The search index no longer makes slow frames (2026-12-26, asked for through Block's coordinator when the walk check failed on main):** first draft on main (pull request 949).
  The index is built a page a frame from the start of a world, and an item page read through every recipe and item about a dozen times, so the day's new items and recipes pushed single pages to 45 to 70 ms and the walk check over its limit of 6 frames over 100 ms.
  The look-ups are now tables built once (`DataLookups`), every page reads as before, and all pages index in about a tenth of the time (`docs/report/2026-12-26-guide-index-speed.md`).
  Not done: the index still builds at least one page a frame whatever is left of the frame's budget, which is fine while the slowest page takes a few milliseconds.
