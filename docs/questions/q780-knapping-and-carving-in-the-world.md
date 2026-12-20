# Questions 780 to 789

Raised by moving knapping and carving into the world (Block's playtest, 2026-12-19: "knapping and carving systems are supposed to be in world but in the window"). See "Open questions" in `ROADMAP.md` for the rules.

780. **How you choose what to make from stock lying in the world.** Answered by Block (2026-12-19): **a short list by the crosshair.**
     Built: E on a workpiece opens `CraftPicker` beside the crosshair, the mouse still captured; scroll or move the mouse to pick, and the highlighted recipe's outline shows on the stone itself.
     The other options were stepping through the recipes with R on the stone alone, and keeping a small window just for choosing.
781. **Should weaving and coil pots move into the world too?** Answered.
     Until then they opened their grid in the crafting window once chosen from the list.
     Options: (a) leave them in the window; (b) work the crossings and coils on the piece in the world, the way knapping now is (recommended later, once the in-world knapping has been played).
     **Answered by Block (2026-12-20): (b) now: work weaving crossings and pot coils on the piece in the world, the way knapping is, without waiting for a knapping playtest.**
     First draft built on `claude/project-thread-wkelge` (`HandWorkModels`); its open choices are questions 1000 to 1003.
782. **Should the crafting window go entirely?** Answered.
     It was reached only for weaving and coil pots; its knapping grid, outline buttons and quality breakdown were no longer used for knapping or carving.
     Options: (a) keep it as it is for weaving and coiling (recommended until question 781 is answered); (b) remove its knapping parts now.
     **Answered by Block (2026-12-20): remove the crafting window entirely as part of moving weaving and coil pots into the world (question 781); the F6 debug path moves to the in-world list.**
     Built on `claude/project-thread-wkelge`: `CraftPanel` is deleted and every workpiece opens the pick list by the crosshair; nothing in the F6 debug menu opened the window, so the in-world list is the only path left.
