# Combining pull requests that belong together (2026-12-24)

Block asked (2026-12-24) for one agent or thread to combine any pull requests that should be combined.
The rule is in `CLAUDE.md` under "Workflow" ("One thread owns combining pull requests").

First sweep, 77 open pull requests, on main 79cb4cd39:

- Carried together: aurochs calves and horns (727, 733: both add models to the one-line `assets/models/voxel_items.json`), and Copilot's two test-only pull requests (811, 812).
- Closed with a comment: 803 (duplicate of merged 794), 805 and 802 (main already has the same work in 132a91082), 699 (a handoff-only draft listing pull requests that are no longer open).
- Proposed to Block, not touched: Kyle's stacks (627, 638, 659; 772, 787, 813; 776, 797, 807; 771, 774, 782; 722, 731).
- Left apart on purpose: 826 and 832 (same lines in `scripts/net/coop_build.gd`, but 826 is a draft whose session is still working on it).
