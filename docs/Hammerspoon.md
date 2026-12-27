# Hammerspoon — the Mac tiling side

For someone new to the macOS window-management setup. `hammerspoon/init.lua` mirrors the SUPER (⌘) binds from `hypr/hyprland.lua` so the same muscle memory carries over. Verified on macOS 26.5.2, Hammerspoon 1.1.1.

## The model — what to expect

**N managed windows on a display = N equal columns.** One window fills the screen (minus the menu bar) — the same behavior as Hyprland's `fullscreen_on_one_column`. A second window splits it in half, and so on, with 3px gaps between columns.

- It is *not* a window manager: no borders, no master/stacking layout, no scrolling past the screen edge. Columns only.
- "Floating" (`⌘⇧V`) means *excluded from the tiler*, not z-order floating — Hammerspoon 1.1.1 has no window-level float API. The window stays exactly where you left it; press again and it re-joins the tiling.
- Workspaces are the per-display macOS user Spaces (turn **Displays have separate Spaces** on). `⌘1`–`⌘0` index *that display's* Spaces, in order.
- Never tiled: the desktop background, notification banners, minimized windows, and anything you've excluded.

## Keybind reference

| Key | Action |
| --- | --- |
| `⌃⌘R` | Force re-tile everything (escape hatch after anything goes sideways) |
| `⌘⇧V` | Exclude / restore the focused window from tiling |
| `⌘h` / `⌘j` / `⌘k` / `⌘l` | Focus the window left / down / up / right (wraps horizontally) |
| `⌘⇧h/j/k/l` | **Swap** the focused window's frame with the neighbour |
| `⌘⌥h` / `⌘⌥l` | Move the focused window to the other monitor |
| `⌘1`–`⌘0` | Switch to the Nth user Space on the display with focus |
| `⌘⇧1`–`⌘0` | Send the focused window to that Space |
| `⌘` + scroll | Previous / next Space (scroll up = previous) |
| `⌘,` / `⌘.` | Focus previous / next column |
| `⌘[` / `⌘]` | Move the focused window one slot left / right in tile order |
| `⌘r` / `⌘⇧r` | Cycle column widths (2 windows only: `0.333 / 0.5 / 0.667 / 1.0`) |
| `⌘⇧U` | Terminal (Alacritty) — new window |
| `⌘Return` | Scratch terminal — toggle a dedicated Alacritty window |
| `⌘⇧I` | Browser (Zen) |
| `⌘⇧O` | Finder |
| `⌘⇧P` | Obsidian |
| `⌘⇧Y` | Close the focused window |
| `⌘F` | App search (Spotlight) — `⌘Space` is swallowed, use `⌘F` |
| `⌘Esc` | Lock the screen |
| `⌘⇧M` | Shut down |

Left native and untouched: `⌘M` minimize, `⌘⇧4` screenshot, `Ctrl+Cmd+F` fullscreen.

Deliberately **not** ported from Hyprland: left-hand `q/w/e/r/t` and `z/x/c/v/b` (workspace switch/send) and system `a`/`s`/`d` (menu/fullscreen/float). On macOS `⌘` is the app modifier, so those would steal Quit/Close/Undo/Cut/Copy/Paste/Bold/Save/Find. Numbers on the Corne Lower layer (`⌘1`–`⌘0`) cover workspaces instead, and `⌘⇧V` covers float. `SUPER+n/m` (absolute monitor) is also skipped — `⌘⌥h/l` covers moving between monitors.

## Setup

- `scripts/mac.sh` brew-installs Hammerspoon and symlinks `hammerspoon/` into `~/.hammerspoon`. On first run, open the Hammerspoon app and approve the **Accessibility** and **Input Monitoring** prompts — without them the hotkeys and the space-sending drag silently do nothing.
- After editing the config: menu bar icon → **Reload**. There is deliberately no reload hotkey (a stale ⌘bind would eat keys you didn't ask for).
- Per-machine tuning lives at the top of `init.lua`:
  - `apps` table — the launcher targets (terminal / fileManager / browser / obsidian)
  - `GAP` — pixels between columns · `ANIM` — animation duration in seconds
  - `MENUBAR` — top inset so the tiler doesn't run under the menu bar; bump it for a taller one
  - `FFM_ENABLED` / `FFM_DELAY` — focus follows mouse (see below)

## Focus follows mouse

macOS has no native focus-follows-mouse, so Hammerspoon emulates Hyprland's `input.follow_mouse = 1`: the first move across a window boundary focuses **and raises** it (`w:focus()`), so `⌘` shortcuts and typing go to it with no click. `FFM_DELAY` (default `0`) optionally adds a dwell before focusing, for anyone who prefers it. Hovering the browser then hitting `⌘F`, or moving back to the terminal and typing, both just work. Only the frontmost app receives `⌘` keys on macOS, which is why this raises rather than focusing in place.

- Boundary-crossing only: moving inside a window never refocuses it, so `⌘h/j/k/l` focus survives a parked cursor until the cursor leaves and re-enters. The 3px gap between columns is a dead zone.
- Paused while dragging, while `⌘` is held (plus a 0.5s grace period after release), while a sheet/dialog is focused, and during Space drags / launch relocations.
- Floating (tiling-excluded) windows are included; system windows (Spotlight, notifications) are not.
- Disable by setting `FFM_ENABLED = false` and reloading.

## Gotchas / gaps vs Hyprland

- Space switches flash Mission Control briefly — that's the native switch, not a bug.
- Sending a window to another Space (`⌘⇧N`) is a **visible simulated drag** of the title bar to the screen edge. `hs.spaces.moveWindowToSpace` is broken on macOS 15/26 (Hammerspoon #3698), so the script does the macOS-native thing: grab the window, drag it to the edge, let the OS switch Spaces with it. The tiler is paused for ~2s per Space crossed while that happens. Needs Input Monitoring.
- `⌘1` may collide with the system App Exposé shortcut — if `⌘1` does nothing, free it under System Settings → Keyboard → Keyboard Shortcuts → Mission Control.
- `⌘F` opens Spotlight via `hs.application.launchOrFocus("Spotlight")`; if that ever stops showing the search field, fall back to a synthetic `⌘Space` keystroke.
- **Launched apps are pulled back to the Space you launched from.** macOS restores fresh launches (Zen/Firefox) on the Space they last used — usually Desktop 1 — instead of the Space you launched from, and `hs.spaces.moveWindowToSpace` is a no-op on macOS 15/26 (the title-bar edge drag doesn't switch Spaces here either). On `launching`, Hammerspoon snapshots the active Spaces and window IDs, then drags any new window born on the wrong Space onto the launch Space's thumbnail in Mission Control — visible, ~2-3s per window, and the user lands on the launch Space, where the tiler then runs. Any app, any display, multiple restored windows; add names to `LAUNCH_EXCLUDE` in `init.lua` to opt an app out. Only fresh launches are corrected — activating an already-running app still switches Spaces. Needs Input Monitoring.