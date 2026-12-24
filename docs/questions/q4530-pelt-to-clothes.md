# Questions 4530 to 4539: the way from a first pelt to warm clothes

Raised by Grok's read-only walk of the hide path from a killed animal to warm clothes (vault task T-0058, 2026-12-24), checked against `main` by Claude Code (vault task T-0069).
The guide-text and hint gaps it found are fixed in the same branch as bugs (`docs/report/2026-12-24-pelt-to-clothes.md`); what is left is design.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4530. **Should a hare's fur make a cloak?**
      The field guide's Clothing page said fur "from hare, wolf, beaver or fox makes a fur cloak", but no recipe makes a cloak from hare fur: hares give mitts and foot wraps (two furs each) only.
      The page first said what was built (a cloak took one wolf or bear fur, two beaver furs or sheepskins, or four fox furs).
      Hares are the first game most players snare, so as built the first cloak waits for a wolf, bear, beaver or several foxes.
      Options: (a) a hare-skin cloak laced from six hare furs, warmer than nothing but below a wolf cloak (hare fur is thin and tears easily); (b) keep hares to mitts and foot wraps (as built).
      Recommended: (a), since it gives an early way to a cloak before winter from the animal the player meets first, and hare and rabbit skin robes were made by many peoples.
      **Answered by Block (2026-12-24, on a card): (a), a hare cloak from six hare furs.**
      Built: recipe `fur_cloak_hare` (6 tanned hare fur, 3 cordage) makes the fur cloak, named "Hare-skin cloak" by its hare fur (`by_material`) and keeping 0.75 of its warmth (`clothing.by_material.hare_hide.comfort_mult`).

4531. **Should the game point a cold player at warm clothes?**
      Nothing in the hints or the journal links being cold to clothes: the first night lines say stay by the fire, and the rest of the hints follow tools, shelter and copper.
      Options: (a) a hint the first time the air you feel is colder than you need (the HUD's cold badge) while you wear only the starting clothes, once a shelter is built: hides make warm clothes, with a link to the guide's Clothing page; (b) a hint when the first autumn frost comes instead; (c) nothing beyond the pelt hints added in this branch.
      Recommended: (a), since it fires when clothes would help and not before.
      **Answered by Block (2026-12-24, on a card): (a), a hint when first cold, after a shelter.**
      Built: `ProgressHints.cold_hint` (`cold_clothes`): once a shelter is built, while the Losing heat badge shows (main passes it in the facts as `cold`) and no worn piece gives warmth beyond the starting clothes (`dressed_warm`), the tips box says hides make fur and leather clothes and names the guide's Clothing page; it stays after warming up until warm clothes are worn or H hides it.

4532. **Keep the pelt hints as built?**
      Built in this branch as a fix for "no hint ever points at hides": once the first fire is lit, carrying a pelt or hide shows its next step in the tips box, the freshest first since a fresh pelt rots in days (`ProgressHints.pelt_hint`): scrape it (knapping a scraper first when none is carried), dry it into rawhide or brain-tan it, smoke it beside a fire.
      Each line hides with H.
      Options: (a) keep them as built; (b) show them only while the player has no fur or leather clothes yet; (c) take them out.
      Recommended: (a).
      **Answered by Block (2026-12-24, on a card): (a), keep them as built.**
