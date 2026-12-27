# Questions 88901 to 88901

Raised by the untyped-declaration check on added lines (pull request 889, asked for by Block, 2026-12-26).

88901. **Should new code with untyped declarations fail CI?**
     Today the `untyped declarations (new lines)` job only writes a note on each untyped `var`, parameter, `for` variable or return that a pull request adds, and never fails.
     Main already has 27,047 such spots in 754 files, and the house habit leaves many `for` loops and lambdas untyped, so a hard gate would meet many pull requests.
     Options: (a) **keep it as notes** and look again after a few weeks of results; (b) fail a pull request that adds any (`--strict`); (c) fail only above a small count per pull request.
     Recommended: (a), since it costs nothing and shows how often new code is untyped before anyone is blocked.
     **Answered by Block (2026-12-27, on a card): (a), keep it as notes and look again after a few weeks of results.**
