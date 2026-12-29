# Open questions: the field guide's tech tree (q4120)

Unanswered questions here are open as issue #1247: answer there.

The tech tree page beside the journal (asked for by Kyle, 2026-12-24; `docs/roadmap/m6-progression-aids.md`, `docs/design/progression-aids.md`).
Kyle decided it only reveals (crafting and the other guide pages stay open).
These are Claude's suggestions for later, not decisions.

4120. **Uses out in the world in the tree:** the tree shows recipes only.
      Should it also open what a thing leads to outside crafting (smelting, washing ore, firing, grinding; `WorldUses`), and building pieces (walls, roofs)?
      Suggestion: yes, as a second kind of branch, once the recipe tree has been played with.
4121. **A drawn tree:** the page is a list of branches (each thing found, then what it leads to).
      Should it later be drawn as boxes joined by lines, laid out by age (stone, copper, bronze)?
      Suggestion: keep the list for now; a drawn view costs a new panel and art, and the list already links every recipe.
4122. **Telling the player when something unlocks:** nothing says so as it happens.
      Should a short line in the tips box say "Unlocked: hafted stone axe (field guide)" the first time a recipe unlocks?
      Suggestion: yes, at most one line a minute so picking up a pile of new things doesn't flood the box.
      **Answered by Block (2026-12-28, on a card): yes ("One tips line, at most a minute"): the tips box says "Unlocked: hafted stone axe (field guide)" the first time a recipe unlocks, no more than one line a minute.** First draft on main (pull request 1118; `UnlockNotes`, `scripts/ui/unlock_notes.gd`).
      **Changed by Block the same day (2026-12-28): one immediate grouped line on first pickup, naming what it opens, plus a small unread dot on newly opened tech tree and guide nodes, instead of one line a minute.** First draft on main (pull request 1151).
