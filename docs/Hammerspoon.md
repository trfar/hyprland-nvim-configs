# Hammerspoon — Mac sidecar

Hammerspoon no longer tiles. AeroSpace (`docs/AeroSpace.md`) owns tiling,
workspaces, focus, move and launchers. This file keeps only what AeroSpace
cannot do. Verified on macOS 26.5.2, Hammerspoon 1.1.1.

## What it does

| Key | Action |
| --- | --- |
| `⌘Return` | Scratch terminal — toggle a dedicated Alacritty window |
| `⌘` + scroll | Previous / next AeroSpace workspace (up = previous) |
| `⌘F` | Spotlight |
| `⌘Esc` | Lock screen |
| `⌘⇧M` | Shut down |
| hover | Focus follows mouse (below) |

Native and untouched: `⌘M`, `⌘⇧4`, `Ctrl+Cmd+F`.

## Focus follows mouse

Emulates Hyprland's `input.follow_mouse = 1`: the first move across a
window boundary focuses **and raises** the window under the cursor, so
`⌘` keys and typing go there with no click (only the frontmost app gets
`⌘` keys on macOS). Boundary-crossing only; paused while dragging, while
`⌘` is held (plus 0.5s grace), and on dialogs. Set `FFM_ENABLED = false`
to disable; inspect with `hs -c 'print(hs.inspect(_ffmDebug))'`.

## Setup

`scripts/mac.sh` installs Hammerspoon and symlinks `hammerspoon/` into
`~/.hammerspoon`. Approve Accessibility + Input Monitoring on first run.
Reload via menu bar icon → Reload (deliberately no reload hotkey).