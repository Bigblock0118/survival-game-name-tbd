# Hot springs and steaming ground (2026-12-27)

Pull request 983, branch `claude/hot-springs`, asked for by Block (thread "Add hot springs and steaming ground").
Design: `docs/design/hot-springs.md`; plan: `docs/roadmap/hot-springs.md`; questions 98301 to 98306.

- Built: a warm pool and two to four steam vents on every volcanic field's flank (`HotSprings`), pale sinter and yellow sulphur ground, soaking that warms you (and overheats you in summer), a pool that never freezes with melted snow round it, no drinking from it, vents that burn, steam plumes seen from 500 m.
- Not built: bottling the hot water (98303), a sulphur item (98302 (a), decided), mud pots, geysers, springs outside volcanic fields.
- Save version: 101 (main was at 100 when taken). Generation now lays hot spring pools, sinter and sulphur ground in the volcanic fields, so the generation golden was written again.
- Tests: `tests/smoke_hot_springs.gd`; the generation golden changes because the ground of the first map's volcanic field changed.
