# Questions 4060 to 4069

Raised by Grok's review of the bronze steps (2026-12-24, in Block's vault, outside the repository).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4060. **What should happen when a bronze tool is right-clicked onto a plain fire?**
      Now any metal piece is annealed like copper (`ColdWork.wants_anneal`, `anneal`): it turns soft ("Annealed", hardness × 0.9), its hammer count is cleared, and the message says "the copper is soft again" even for bronze.
      Bronze tools are re-edged with the whetstone (Block, question 3466), but the hammer's cold re-edge also still takes bronze, so an annealed bronze tool can be hammered hard again.
      Real bronze smiths did anneal bronze and harden its edges by cold hammering, so annealing it is true to life; the risk is a player softening a good bronze tool by mistake.
      Options were: (a) **anneal bronze like copper, and fix the message to name the metal** (recommended: true to life, and the hammer puts the edge back); (b) refuse finished bronze tools on a plain fire ("Bronze needs no annealing: whet its edge with a whetstone"), still annealing bronze bars, sheet and wire; (c) refuse all bronze on a plain fire.
      **Answered by Block (2026-12-24, on a card): (a), bronze anneals like copper; the message names the metal (built in pull request 703).**
