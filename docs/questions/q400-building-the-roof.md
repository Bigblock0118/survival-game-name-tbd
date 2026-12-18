# Questions 400 to 403

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by building the roof, ground and woodwork answers (branch `claude/project-thread-98aih8`; Claude's first-draft choices, open until someone agrees):

400. **Corner by default?** C now switches a roof covering between straight pieces and corners, and it starts on straight, so a hip or valley needs C first.
     Keep straight as the start, or start on corners (the old behaviour) and press C for a gable's overhang?
     **Answered by Kyle (2026-12-18): keep straight as the start,** as built; C for a hip or valley corner.
     Block agrees (2026-12-18, on a card).
401. **Dugout trough size:** every dugout trough holds 150 l whatever log it came from (capacity is per item today).
     Keep one size, or scale it by the log's length and thickness (needs capacity on the stack)?
     **Answered by Kyle (2026-12-18): keep one size** (150 l), as built, until boats or bigger stores need more.
     Block agrees (2026-12-18, on a card).
402. **Cutting a lashed log loose:** cordage right-clicked on the hauler again rolls the log off beside it.
     Keep that, or add a button in the hauler's panel?
     **Answered by Kyle (2026-12-18): add a "Cut loose" button** to the hauler's open storage panel (shown while a log is lashed on; it needs a new `request_*`, with its `ReplicaAuthority` override and `FORWARDED` entry).
     **Built (first draft):** a "Cut loose" button beside "Unhitch" in the open hauler's panel, shown while a log is lashed on (`request_cut_loose`, `Haulers.cut_loose`, forwarded for co-op clients); it rolls the log off beside the hauler like the cordage right-click, which still works, and needs no cordage.
403. **Roof layer numbers:** up to 3 extra layers, each adding 0.12 of the piece's insulation; grass thatch 0.75 of reed.
     Keep these first-draft numbers?
     **Answered by Kyle (2026-12-18): keep them** until a playtest shows a problem.
     Block agrees (2026-12-18, on a card).
