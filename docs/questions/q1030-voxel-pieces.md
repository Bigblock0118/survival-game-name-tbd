# Questions 1030 to 1039: voxel placed pieces

Raised while rebuilding the round placed pieces as voxels (Block, 2026-12-20, question 961; branch `claude/project-thread-0gwfsh`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1030. **Sap scars off the birch trunk?** `SapTaps.bore_pos` puts a bore at the tree entity's `radius` (0.25 m for a 12 m birch), but the pack birch's trunk is narrower at bore height, so a healed scar to the side can float just off the bark (seen in the sap tap previews, before and after the voxel rebuild).
     Options: (a) place bores and scars on the drawn trunk's surface (the pack model's girth at 1 m; recommended); (b) leave it.
     **Answered by Block (2026-12-21): (a), place sap bores and scars on the drawn trunk's surface. NEEDS CODE.**
     **Built (2026-12-21, branch `claude/project-thread-3k891c`): `TreeBark.bore_pos`, used by `SapViews`.**
1031. **Built fallbacks with round parts?** The built travois and sledge (`HaulerMeshes._travois_mesh`, `_sledge_mesh`), the built raised cache and the bucket, trough and tub fallbacks (`PieceMeshes.bucket_mesh`, `trough_mesh`, `StorageMeshes._vessel_mesh`) still use cylinders, but are drawn only when a pack or voxel model is missing, which no current item hits.
     Options: (a) remove the fallbacks and fail the smoke test if a model goes missing (recommended); (b) rebuild them as voxels too; (c) leave them.
     **Answered by Block (2026-12-21): (c), leave the unused round-part fallbacks as they are.**
