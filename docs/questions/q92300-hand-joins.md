# Questions 92301 to 92399

Raised by putting tools together part by part in the hands (asked for by Block, 2026-12-26; pull request 923).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

92301. **Which tools are put together in the hands after the axe:** Block asked for the axe "and" multipart recipes like it.
       Options: (a) all the stone-age hafted tools (ground stone axe and adze, stone knife, stone-tipped spear, flint sickle, harpoon, incisor chisel); (b) those, plus the copper and bronze tools' hafting, their cast heads hammered and ground on the ground first; (c) only the axe for now.
       **Answered by Block (2026-12-26, on a card): (b), those plus metal tool hafting.**
       Built in pull request 923: the metal recipes stay one recipe each, worked on a workpiece up to the hafting and handed back ready to haft, rather than split into two recipes and a new head item each.
92302. **What stays on the ground:** originally arrows and darts (a head, a shaft, glue and feathers, often made by the dozen), the bronze saw (riveted, not lashed) and riveted smith's tongs, and every other steps recipe (clothes, baskets, building pieces, containers, machines, anything hewn, knapped or sealed).
       Options: (a) **keep them on the ground as built** (recommended: none is a head bound to a handle); (b) move arrows and darts to the hands too.
       **Answered by Block (2026-12-27, on a card): (b), arrows and darts are put together part by part in the hands too; the riveted saw and tongs and the other steps recipes stay on the ground.** Implementation: first draft on main (pull request 979).
92303. **Taking an unfinished piece apart:** originally a piece in the hands could only be finished (taking a half-made workpiece apart gives every part back, Block's question 16).
       Options: (a) **hold R with the piece in the off-hand and the main hand empty to take it apart, every part back unchanged** (recommended: matches question 16); (b) no taking apart.
       **Answered by Block (2026-12-27, on a card): (a), hold R with the piece in the off hand and the main hand empty to take it apart, every part back unchanged.** Implementation: first draft on main (pull request 979).
92304. **A piece with only optional parts left:** built as finished by holding R with the off-hand empty (a stone knife glued and not bound, so glue and cordage together can still both go on; Block, 2026-12-25: "Glue or cordage, either", both best).
       Options: (a) **as built** (recommended); (b) finish it as soon as nothing required is left, so glue first leaves no chance to bind it too.
       **Answered by Block (2026-12-27, on a card): (a), as built: the player finishes it by holding R.**
92305. **The notched head's picture:** the head's icon and ground model now show the notches, drawn by `tools/items/notched_axe_head_art.py`.
       **Answered by Block, 2026-12-26:** shown the before and after sheet, "it looks good".
