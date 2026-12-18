# Build reports, one file per change

Since 2026-12-18 (asked for by Block), a branch that builds something writes its report here as a new file, `<yyyy-mm-dd>-<topic>.md`, instead of adding an "Also in this build" section to `REPORT.md`.
New files never conflict with each other, so parallel pull requests merge cleanly.

Write it like the "Also in this build" sections in `REPORT.md`: who asked for it, the branch, what the player sees, how it works, how it was tested, and what is left.
One sentence per line.
At the end of a milestone, the reports for it are folded into `REPORT.md`.
