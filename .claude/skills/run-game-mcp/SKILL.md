---
name: run-game-mcp
description: Run the real game on a PC without showing a window, press its menus, send keys, mouse and injected controller events, and take screenshots, through the Godot MCP Runtime server. Use when a change to a menu, panel, HUD or input needs a real frame drawn or a button pressed, which the smoke and boot tests cannot do.
---

# Driving the running game with the Godot MCP Runtime

Chosen by Block on 2026-12-26 after a trial on his PC (`docs/roadmap/agent-tools.md`): keep it and use it where it fits.
The rule is "Driving the running game from an agent" in `CLAUDE.md`.
It needs a PC with Godot 4.8 and Node 20 or newer, so the thread runs on Block's or Kyle's PC through Remote Control; it has not been tried in a cloud container.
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
