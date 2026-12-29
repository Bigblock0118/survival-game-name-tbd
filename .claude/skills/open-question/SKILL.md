---
name: open-question
description: Record an open design question as a GitHub issue, or a tuning number as built in docs/questions. Use when a choice comes up that ROADMAP.md does not cover, when a number needs recording as built, or when Block or Kyle answer a question.
---

# Record an open question

The rules are "Open questions stay open until one of them answers" in `CLAUDE.md` and "Open questions" in `ROADMAP.md`.

## A question that needs an answer

Open one issue per group, labelled `decision:needed`:

```sh
gh api repos/Bigblock0118/survival-game-name-tbd/issues -f title="Open questions: <topic>" -F body=@question.md -f "labels[]=decision:needed"
```

Body, one sentence per line, numbered inside the issue:

```
Raised by <what and who>, pull request N.

1. **Short title:** what the choice is and why it came up.
   Options: (a) **the one built or proposed**; (b) another; (c) another.
   Recommended: (a), with the reason in a clause.
```

- Refer to it as `#N`, or `#N.2` for the second question in it.
- Your own suggestion is a question, not a decision.
- A question that would change a decision the other developer recorded gives both views, and the build stays on the recorded decision.
- If the other developer already answered a related question, say what they picked.
- The repository is public: no private details, and no `@` before a name you don't mean to notify.

## A question about a number only

Where the mechanic is decided and only how much is open (a time, an amount, a chance, a distance, a multiplier), no issue is opened.
Write it in `docs/questions/q<first number>-<topic>.md`, numbered from the pull request's number times 100 (pull request 812: 81201 to 81299), with the value built and why, and end it with this line:

```
     **As built until a playtest (Block's rule, 2026-12-24).**
```

It counts as answered for building and is not put to anyone.
`python3 .github/scripts/tuning_questions.py` lists them for the playtest's check sheet.
Whether a mechanic exists, how it works, what the player sees and anything under "Leave alone" are still asked.

## Asking

Put the choices to the person you are working with, with a recommendation, a few at a time, and keep building what does not depend on them.

## When it is answered

- Only Block's or Kyle's own words answer it: a card or a message in your thread, or a comment they typed on the issue (no agent footer or `Agent:` line).
- Record the decision in the plan file it belongs to, with who made it, in the same pull request as what follows from it.
- If it has a number in `docs/questions/`, mark it in place too: `**Answered by Block (2026-12-28): (a).**`; numbers are never reused.
- Comment the answer on the issue, and close it once all its questions are answered.
