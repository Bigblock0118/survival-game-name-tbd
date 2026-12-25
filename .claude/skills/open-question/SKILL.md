---
name: open-question
description: Record an open design question in docs/questions with the right number and form. Use when a choice comes up that ROADMAP.md does not cover, when a tuning number needs recording as built, or when Block or Kyle answer a question.
---

# Record an open question

The rules are "Open questions stay open until someone answers them" and "Question numbers come from the pull request's number" in `CLAUDE.md`, and "Open questions" in `ROADMAP.md`.

## Number and file

1. Open the draft pull request first.
2. Number from its number times 100: pull request 812 has 81201 to 81299.
3. Write them in one new file, `docs/questions/q<first number>-<topic>.md`, starting `# Questions 81201 to 81203` and a line on what raised them.
   CI fails a new file numbered from another pull request's hundred.

## Form

One sentence per line.

```
81201. **Short title:** what the choice is and why it came up.
     Options: (a) **the one built or proposed**; (b) another; (c) another.
     Recommended: (a), with the reason in a clause.
```

- Your own suggestion is a question, not a decision.
- A question that would change a decision the other developer recorded gives both views, and the build stays on the recorded decision.
- If the other developer already answered a related question, say what they picked.

## A question about a number only

Where the mechanic is decided and only how much is open (a time, an amount, a chance, a distance, a multiplier), write it the same way with the value built and why, and end it with this line:

```
     **As built until a playtest (Block's rule, 2026-12-24).**
```

It counts as answered for building and is not put to anyone.
`python3 .github/scripts/tuning_questions.py` lists them for the playtest's check sheet.
Whether a mechanic exists, how it works, what the player sees and anything under "Leave alone" are still asked.

## Asking

Put the others to the person you are working with as choices with a recommendation, a few at a time, and keep building what does not depend on them.

## When it is answered

- Mark it in place: `**Answered by Block (2026-12-24): (a).**` plus what was built.
- Record the decision in the plan file it belongs to, with who made it, in the same pull request.
- Answered questions stay in the file, so their numbers are never reused.
