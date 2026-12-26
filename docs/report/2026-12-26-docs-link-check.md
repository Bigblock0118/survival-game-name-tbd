# A link check for the Markdown files, and two more skills (2026-12-26)

Chosen by Block on a card, 2026-12-26 ("Docs link check and two skills"), from what the project reviews had left.
Pull request 884. No game code, data or save version change.

- `.github/scripts/doc_links.py` reads every `.md` file git tracks and checks each link that points inside the repository: the file or folder it names exists, and a `#heading` on a Markdown file is one of that file's headings.
  Web and mail links are not fetched, and links inside code fences and code spans are not read.
  The `changes` job of `.github/workflows/smoke-test.yml` runs it for every push, docs-only or not, so it reports on drafts too.
- Main had 923 Markdown files and 500 such links when it was added, none broken (the one broken link the tools review found was fixed in pull request 862), so the check starts green and fails only on a link a change breaks.
- Two skills in `.claude/skills/`: `playtest-build` (pick a green commit on `main`, tag it, find the prerelease, file the results and the `Played` lines) and `failing-check` (which check failed on which commit, its log, what kind of failure it is, how to reproduce it, when one re-run is right).
  They hold steps from `docs/playtest/README.md`, `CLAUDE.md` and `.claude/rules/ci.md`, and decide nothing.
- `CLAUDE.md`, `CONVENTIONS.md` and the `run-tests` skill name the new check.

Tested: the script on main's files (0 broken), and on a scratch file with a missing file, a missing heading, a good link, a link in a code span and one in a code fence (the two broken ones reported, exit status 1).
The playtest skill's tag push was not run: no playtest build has been asked for.
