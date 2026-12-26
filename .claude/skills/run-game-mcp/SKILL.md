---
name: run-game-mcp
description: Run the real game on a PC without showing a window, press its menus, send keys, mouse and injected controller events, and take screenshots, through the Godot MCP Runtime server. Use when a change to a menu, panel, HUD or input needs a real frame drawn or a button pressed, which the smoke and boot tests cannot do.
---

# Driving the running game with the Godot MCP Runtime

Chosen by Block on 2026-12-26 after a trial on his PC (`docs/roadmap/agent-tools.md`): keep it and use it where it fits.
The rule is "Driving the running game from an agent" in `CLAUDE.md`.
It needs Godot 4.8 and Node 20 or newer: a thread on Block's or Kyle's PC through Remote Control, or a cloud thread (see "In a cloud thread").
It does not replace the smoke test, the boot test or the F10 benchmark (skill `f10-benchmark`), and it says nothing about frame rates.

## Use it for

- A menu or panel that must show up and not be empty: take a screenshot and look at it.
- A button that must do something: press every button of a screen and see which ones change nothing.
- A controller change: inject pad events and read where focus goes.
- A bug that only shows on the third screen of a flow, found by walking the flow.

## Rules

- Only on a throwaway clone made by `tools/mcp-runtime/setup.sh`, never in a working copy or the clone kept for benchmarks.
  The tool adds an autoload to `project.godot` and a line to `.gitignore` of the copy it runs in, and removes only the first.
- The clone gets an `override.cfg` with its own user folder.
  Without it the game opens the developer's real saves, settings and logs.
- Run the game with `background: true`, so no window takes over the screen.
  If a window must be shown, ask first: the person may be playing.
- Never press `Update`, `Save report`, or the co-op `Host this game`, `UPnP` and `Join`: they run git, open a folder or the browser, or open ports on the router.
- `run_script` can read and write any file the user can: use it only for the clone's own game state.
- Stop what you started: `stop_project`, then `node call.mjs --quit`, and check with `tasklist` that no `node` or Godot you started is left.
  Other Godot processes on the PC may belong to another thread's test: leave them alone.
- Nothing from the clone is pushed.
  Screenshots go in the pull request only if they are small and show something the description needs.

## Steps

1. Make the clone, in a new folder outside every working copy (about 90 s, most of it Godot's first import):
   ```
   GODOT="<path to the Godot 4.8 console exe>" tools/mcp-runtime/setup.sh <new folder> [branch]
   ```
   Give a branch name to test a pull request's branch.
2. In `<new folder>/mcp`, start the driver and leave it running (as a background command):
   ```
   GODOT_PATH="<path to the Godot 4.8 console exe>" node driver.mjs
   ```
3. Start the game, and wait about 10 s for it:
   ```
   node call.mjs run_project '{"projectPath":"<new folder>/game","background":true}'
   ```
   On Windows give `projectPath` as a Windows path (`C:/...`), not the `/c/...` form Git Bash prints.
4. Look and press:
   - `node call.mjs take_screenshot '{"responseMode":"path_only"}'` prints a PNG path: open that file.
   - `node call.mjs get_ui_elements '{"filter":"Button"}'` lists the buttons with text, path, rectangle and whether they are disabled.
   - `simulate_input` takes `actions`: `{"type":"click_element","element":"<path from get_ui_elements>"}`, `{"type":"key","key":"Escape"}`, `{"type":"mouse_button","x":..,"y":..}`, `{"type":"action","action":"ui_accept"}`, `{"type":"wait","ms":500}`.
     Put long JSON in a file and pass `-`: `node call.mjs simulate_input - < actions.json`.
   - `get_debug_output` shows what the game printed; the game's own log is in the clone's user folder.
5. Stop: `node call.mjs stop_project`, then `node call.mjs --quit`.
   Then `git status` in `<new folder>/game` shows only `.gitignore`.
   Delete the folder when you are done, and the user folder named in its `override.cfg` under the OS's app data folder.

## In a cloud thread

Tried 2026-12-26 in a container with Godot 4.8, Node 22 and `xvfb-run`: the same setup, driver and calls work, and it needs no Remote Control and no one at the keyboard.
Godot finds no Vulkan there, switches to OpenGL 3 on Mesa's software renderer and says so in the debug output.

- Start the driver under a virtual screen: `GODOT_PATH=/usr/local/bin/godot xvfb-run -a -s "-screen 0 1280x720x24" node driver.mjs`, and set `GODOT=/usr/local/bin/godot` for `setup.sh`.
- Measured: `setup.sh` 57 s (import 50 s), game to first screenshot 5 s, screenshot 0.4 to 1 s, a new world up to the character creator and the HUD under 60 s.
  Start screen, Options, a new world, the character creator and the in-world HUD were all drawn and read.
- What it shows is the compatibility renderer on the CPU: layout, text, which panel is open and which button reacts are right, but light, shadow, colour and speed are not what the game does on a graphics card (`CLAUDE.md`, "Ask before rendering screenshots").
  Judge a look or a frame time on Block's PC (`f10-benchmark`), not from these shots.
- `CLAUDE.md` says to ask before rendering screenshots: in a cloud thread the person asked for it by naming this skill or the check, otherwise ask first.
- The Update, Save report and co-op buttons rule applies in the cloud too: they run git, open a folder or open ports from the container.
- Button node names such as `@Button@312` change from run to run, so find a button by its text in `get_ui_elements` and click the path it prints.
- A click that starts a world is answered at once, but the game then does not answer for a while: call `get_ui_elements` or take the screenshot after waiting, and treat a 10 s screenshot timeout as "still loading".
- Stop what you started and check with `pgrep -af "godot|driver.mjs|Xvfb"`.

## What goes wrong

- The first start of a clone needs the import (`setup.sh` does it); without it every world fails to open.
- Starting a new world takes about a minute and the game does not answer screenshots meanwhile: a screenshot in that time times out.
  Wait, then ask again.
- Option panels change size per tab, so a click by coordinates goes stale after the first click.
  Use `click_element` with the path from `get_ui_elements`.
- In Git Bash a path that starts with `/` in an argument is turned into a Windows path; for node scripts that take paths of the game's tree (`/root/Main/...`) set `MSYS_NO_PATHCONV=1`.
- Reusing a request name makes `call.mjs` read an old reply: it names each request itself, so do not copy replies by hand.
- There is no joypad input type.
  Inject events from `run_script`: `Input.parse_input_event(InputEventJoypadButton.new())` with `device`, `button_index` and `pressed` set, then the release.
  This reaches focus and `ui_*` actions like a real pad, but not device connection, device names or button prompts.
- `run_script` takes a script that `extends RefCounted` with `func execute(scene_tree: SceneTree) -> Variant`.
  A compile error comes back as the reply and also lands in the game's log.
