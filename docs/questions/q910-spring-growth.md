# Questions 910 to 919

Raised by spring growth (asked for by Kyle, 2026-12-19: brighter spring leaves, and spring shoots on the pines, spruces and yews).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

910. **Should the spring grass green up brighter too, like the leaves?**
     Built: only tree leaves and needles change in spring; grass keeps Block's season look (dry straw greening again by `dry.green_by` of the spring).
     Options: (a) **leave the grass as it is** (recommended: Block's straw-to-green already reads as spring, and a brighter lawn would fight the leaves for attention); (b) give grass blocks and tall grass the same fresh lift through the early spring.
     **Answered by Block (2026-12-20): (b), grass blocks and tall grass get the same fresh lift through the early spring.**
     Built 2026-12-20 (first draft, branch `claude/project-thread-1630hu`): `season_spring_grass` lifts the green parts of grass blocks and tall grass by `lift_grass` in `data/climate.json` "season_look" "spring", before they dry; previews in `previews/spring-water/` (project files).
