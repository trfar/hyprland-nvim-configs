# Hyprland Basics

**The idea:** monitors hold workspaces, workspaces hold windows. You never
dock a window — you send it to a workspace, and the workspace tiles it.
No snapping, no drag-to-resize.

- Workspaces 1–10 (`0` = 10). Dual monitor: 1–5 on the main monitor,
  6–10 on the second. Single monitor: all ten on the one screen.

## Layouts

- **Scrolling** (1–5): windows are columns; one fills the screen, a second
  makes two halves. `SUPER+,/.` scroll the view, `SUPER+R` cycles column
  widths, `SUPER+[` / `]` merge / un-merge a column.
- **Master** (6–10): one big window on top, the rest stacked below.
  `SUPER+g` cycles the stack direction.

## Keymap (`SUPER` = Windows key)

**Apps:** `SUPER+Y` close · `U` terminal · `I` browser · `O` file manager ·
`P` Obsidian · `A` / `F` app menu · `Return` scratch terminal.

**Windows:** `SUPER+hjkl` focus · `SUPER+SHIFT+hjkl` move ·
`SUPER+ALT+h/l` send to other monitor and follow · `SUPER+1…0` workspace
(`SHIFT` sends the window there) · `SUPER+scroll` cycle workspaces ·
`SUPER+S` fullscreen · `SUPER+D` float · `SUPER+SHIFT+C` screenshot to
clipboard · `SUPER+LMB` drag / `RMB` resize.

**Quick workspaces:** `SUPER+q/w/e/r/t` → 1–5, `SUPER+z/x/c/v/b` sends the
window to 1–5.

**System:** `SUPER+Esc` lock · `SUPER+SHIFT+M` shutdown · media keys work
natively.

## Debug loop

Everything the keymap does is a `hyprctl` call:

```sh
hyprctl monitors          # what Hyprland sees
hyprctl dispatch …        # do anything the keybinds do
hyprctl reload            # re-read the config
```

## Config

| File | What |
| --- | --- |
| `hyprland.lua` | Shared config: look, keybinds, workspaces |
| `.env` | Per-machine: monitors, wallpapers, apps (see `README.md`) |
| `monitors.lua` | Optional per-machine escape hatch (rotation, VRR) |
| `hyprlock.conf`, `hypridle.conf` | Lock screen, idle timers |