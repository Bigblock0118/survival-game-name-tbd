# Questions 1680 to 1689

Raised by the video memory pass for 6 GB cards (asked for by Block, 2026-12-21; report `docs/report/2026-12-21-video-memory.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1680. **Lighter anti-aliasing on High at 1440p?** The screen's render buffers are the largest part of video memory left: about 470 MB at 1900 x 1070 on High, of which 4x MSAA is about 280 MB; at Kyle's 2560 x 1440 that is about 860 MB, about 510 MB of it MSAA.
      2x MSAA would save about half of the MSAA part, and none (or the cheap screen-space AA) all of it, but edges of leaves, trunks and blocks would look rougher.
      Options: (a) **keep 4x on High, and let the Anti-aliasing option drop it on a 6 GB card** (recommended until Kyle's next F10 run shows video memory is still over his card's 6 GB); (b) High uses 2x MSAA from 1440p up; (c) High uses 2x MSAA everywhere.
      **Answered by Block (2026-12-21, on a card): (a), keep 4x MSAA on High and let the Anti-aliasing option drop it on a 6 GB card, until Kyle's next F10 run shows whether video memory is still over.**

1681. **Compress the pack tree models' textures?** The birch and oak models' bark and leaf textures (`assets/models/trees/`, 14 files) are kept uncompressed with mipmaps, about 35 MB; compressed like the far views (question 1601) they take about 9 MB.
      Compression softens fine detail a little, most visible on bark up close.
      Options: (a) **render before and after pictures up close first, then decide** (recommended, as for question 1601); (b) compress them now; (c) leave them.
      **Answered by Block (2026-12-21, on a card): (a), render close-up before and after pictures first, then decide; pictures not made yet.**
      Pictures made (2026-12-22, `/mnt/project-files/previews/tree-textures-close/`, report `docs/report/2026-12-22-grass-ground-animal-answers.md`): now, the far views' S3TC (about 6 MB instead of about 46 MB of video memory; faint grey-green blotches on bark up close) and high-quality BPTC (about 12 MB; no pixel off by more than 9 of 255).
      **Answered by Block (2026-12-22, on a card): compress them with high-quality compression (BPTC).** Built on branch `claude/project-thread-gdkn74`: the 14 `assets/models/trees/*.jpg` import VRAM compressed, high quality, with mipmaps.

1682. **Keep the merged tree and plant models only in main memory?** `ModelMeshes` keeps each merged pack model (about 30 MB: the full and lighter birch and oak, the pack plants and items) on the graphics card although the game draws its faded copies and only reads the merged ones back for the cut, the fall and the bark.
      Keeping them in main memory instead saves those 30 MB of video memory for about the same in main memory.
      Options: (a) **leave it until a 6 GB card still runs short after questions 1680 and 1681** (recommended); (b) do it now.
      **Answered by Block (2026-12-21, on a card): (a), leave it until a 6 GB card still runs short after questions 1680 and 1681.**
