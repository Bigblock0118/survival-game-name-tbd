# Questions 87200 to 87299: a field guide that is easier to read

Raised by the readability pass (asked for by Block, 2026-12-25: "the field guide needs to become easier to read, more user friendly, and more logically organized"; pull request 872, report `docs/report/2026-12-25-field-guide-reading.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

87200. **Should the longest pages be split into shorter ones?** Open.
       After pull request 872 every page has a summary line, headings and links to its sections, but some pages are still very long: Seasons, weather and air temperature (about 5,200 letters, eight sections), Traps and fishing (4,700, ten), Pottery (4,200), Berry juice and berry wine (4,100, eleven), Bees and honey (3,900), Hunting (3,800) and Where to find things (3,800).
       Splitting a page means moving its text into new pages in `data/guide.json`, which about 25 open pull requests also edit, so it is safest done page by page once the pull requests touching that page have merged.
       Options:
       (a) Split the longest pages by their sections into two or three pages each (for example Weather and storms, Snow and ice and Summer heat out of the seasons page; Land traps, Fish traps and lines and Weirs out of traps), one page at a time as their open pull requests merge (recommended).
       (b) Keep them as they are, with headings and the links at the top.
