# Question 91

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the tree shape rework:

91. **Thicker trunks (suggested by Kyle):** answered by Block (2026-12-17): **thicker for real**: trunk radius grows to about 0.2–0.45 m (from 0.14–0.30 m), so big trees take more chops, leave bigger stumps and logs and give more raw timber, and the look matches what felling leaves.
    This changes felling balance and needs a save version bump.
    Built on branch `claude/answers-trunks` (world generator radius 0.2–0.45 m, each bucked length gives `Gathering.buck_pieces` raw timber by cross-section, save VERSION 20).
    Follow-up (Kyle chose, 2026-12-18): Block's oak and birch pack models were scaled by height only, so every birch showed the same slim trunk whatever its radius; now each is drawn with a copy of its model whose trunk is widened or slimmed toward the tree's radius (`TreeGirth`, steps 0.7 to 1.75 times the model's trunk, `girth` heights in the model entry so the crown keeps its shape).
    The baked far views are unchanged.
