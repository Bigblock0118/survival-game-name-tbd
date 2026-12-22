# Questions 1720 to 1722

Raised by the Windows export and the Low walk check (questions 1616 and 1617, answered by Block, 2026-12-21; `docs/roadmap/hardware-targets.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1720. **Does the Windows build start on a Windows PC?** CI builds it on Linux and can only check the files it makes; Godot's Direct3D 12 path on Windows needs helper libraries that this export doesn't put beside the `.exe`.
      Options: (a) **Block or Kyle runs the CI build once on a Windows PC and says what happens; if it does not start, set the renderer for Windows to Vulkan in `project.godot` or add the helper libraries** (recommended: it is the only way to know); (b) set Windows to Vulkan now without testing (changes what Block's and Kyle's own runs use, which the F10 numbers were taken on); (c) leave it until a playtest build is wanted.
      **Answered by Block (2026-12-21, on a card): (a), Block or Kyle runs the CI build once on a Windows PC and says what happens; if it does not start, Windows is set to Vulkan or the helper libraries are added.**
      Result (Block, 2026-12-22): the CI build of main starts and plays on Block's PC (RTX 4070); his F10 runs from it, without the debugger, gave 91.6 FPS on High and 124.4 FPS on Medium, so neither fix is needed.

1721. **Where should playtesters get the build?** Today it is a CI artifact on each pull request and each push to main, kept 14 days, and only someone signed in to GitHub with access to the repository can download it.
      Options: (a) **leave it as an artifact for now** (recommended: nobody outside the two developers plays yet); (b) attach it to a GitHub release when a version is tagged (a public link anyone can use, since the repository is public); (c) host it somewhere else.
      **Answered by Block (2026-12-21, on a card): (a), leave it as a CI artifact for now.**

1722. **One file or two?** The build is an `.exe` (about 105 MB) and a `.pck` (about 208 MB) that must stay together; the `.pck` can be embedded in the `.exe` to make one file of about 310 MB.
      Options: (a) **two files in one zip, as now** (recommended: the `.exe` starts and updates faster, and an embedded one gains nothing before there are releases); (b) one embedded `.exe`.
      **Answered by Block (2026-12-21, on a card): (a), two files (.exe and .pck) in one zip, as now.**
