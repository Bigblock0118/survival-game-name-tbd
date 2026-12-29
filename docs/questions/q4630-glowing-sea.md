# Questions 4630 to 4639: the glowing sea

Unanswered questions here are open as issue #1253: answer there.

Raised by Kyle's pick of glowing water on warm summer nights, 2026-12-24 (`docs/roadmap/glowing-sea.md`).
The numbers below are this branch's suggestion, written as notes for Block's graphics work; none of them is decided.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4630. **Who builds it, and when?**
      Kyle asked that it be left to Block because it is hard graphics work; it edits the sea's shader, which pull requests 643 and 683 also change.
      Options:
      (a) Block builds it after 643 and 683 are on `main` (recommended).
      (b) Kyle's Claude builds it with Block's direction.
      (c) Leave it for later.
4631. **How often should the sea glow?**
      Proposed: a bloom on about one warm night in four, lasting a few nights and covering part of a coast, never in winter and little in storms.
      Options:
      (a) Some nights, as proposed (recommended).
      (b) Every warm calm night, so it is always there to see.
      (c) Rare, a few nights a summer.
4632. **What lights the water?**
      Proposed: surf and wave breaks, and a trail behind swimmers and canoes. Fish and thrown things could follow.
      Options:
      (a) Surf, swimmers and canoes first (recommended).
      (b) Surf only, nothing from the player.
      (c) Also fish and thrown items from the first draft.
4633. **Should the moon dim it?**
      In life a bright moon washes the glow out.
      Options:
      (a) Yes, strongest on dark nights (recommended).
      (b) No, the same on every night.
4634. **Should it add real light?**
      Proposed: no, only the water's own colour, so there is no cost and it never lights the player.
      Options:
      (a) Colour only (recommended).
      (b) A faint light on the shore and boats at the brightest breaks (more cost on Low).
4635. **Do lakes and rivers glow?**
      Proposed: sea only, as it is in life.
      Options:
      (a) Sea only (recommended).
      (b) A rare fresh-water glow in the warmest fens and ponds.
4636. **Should the glow be a gameplay clue?**
      Not in the first draft. Later it could show a school of fish by its trail, or a safe landing by its surf.
      Options:
      (a) Looks only for now (recommended).
      (b) Plan a use with the fishing work.
