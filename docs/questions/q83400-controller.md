# Questions 83400 to 83499

Raised by controller support (asked for by Block, 2026-12-24: "Could we implement controller support, I know it would be feasible with steam input."; pull request 834).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

83400. **The default pad layout:** built as a first draft in `data/controls.json` (Xbox names): left stick walk, right stick look, A jump (Space), B drop (Q), X interact and hold to work (E), Y inventory (Tab), LB and RB the previous and next hotbar slot, RT use and hit (left button), LT place (right button), L3 sprint (Shift), R3 sneak (Ctrl), D-pad up map (M), down swap the off hand (F), left inspect (I), right quick draw (X), Start the Esc menu, View (Back) tapped the field guide (G).
       Held, View is a second layer: with A sleep (Z), B dismiss a hint (H), X turn an outline or mark a map (R), Y snuff or change grip (C), RB the emote wheel (B), LB chat (T).
       Options: (a) **keep this layout** (recommended: it follows the layout most survival games on pads use, jump on A and use on the triggers); (b) swap B and R3 so B sneaks and R3 drops; (c) another layout Block or Kyle describes.
       **Answered by Block (2026-12-24): (a), keep this layout.**
83401. **Button prompts:** what should they say with a pad? Before stage 2, hints and the target box still said "E" and "left click".
       Options: (a) **follow the pad: Xbox letters for Xbox pads and Steam Input, PlayStation shapes for PlayStation pads** (recommended); (b) Xbox letters always; (c) plain words ("interact button") with no pad pictures.
       **Answered by Block (2026-12-24): (a), follow the pad.**
       **Built (2026-12-24, pull request 834): `PadPrompts` swaps key and click words for the pad's button names and pictures in hints, tips, messages, the target box and the field guide, Xbox or PlayStation by the pad's name.**
83402. **Sprint and sneak on the pad:** built as hold (hold L3 to sprint, hold R3 to sneak), as Shift and Ctrl are held on the keyboard.
       Options: (a) hold, as built; (b) **toggle: click L3 once to sprint until you stop, click R3 once to sneak until clicked again** (recommended: holding a stick in while steering it is tiring); (c) an option in Options, toggle by default.
       **Answered by Block (2026-12-24): (b), toggle.**
       **Built (2026-12-24, pull request 834): `toggle_sprint:Shift` on L3 lets go when the left stick comes back to the middle or L3 is clicked again, `toggle:Ctrl` on R3 lets go on the next click; both let go when a menu opens.**
