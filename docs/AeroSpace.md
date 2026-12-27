# AeroSpace — Mac tiling

AeroSpace owns tiling, workspaces, focus and launchers on this single-screen
Mac. Config: `aerospace/aerospace.toml` (symlinked to `~/.config/aerospace`).
Hammerspoon is a sidecar only — see `docs/Hammerspoon.md`.

## Model

- Workspaces 1–10, persistent, one display. AeroSpace emulates workspaces
  itself; native Spaces are not used.
- Root `tiles` / `horizontal`, gaps inner 3 / outer 0. Normalizations are
  off, so containers nest freely and `split` sticks. `⌃⌘R` resets a
  workspace's tree.
- New windows aim for `h_tiles [oldest left, v_tiles [right stack]]`:
  left window takes the left half, later windows stack on the right.
  `new-window.sh` automates this for the launchers.

## Keybinds

| Key | Action |
| --- | --- |
| `⌘h/j/k/l` / `⌘⇧h/j/k/l` | Focus / move (wraps) |
| `⌘1`–`⌘0` / `⌘⇧1`–`⌘⇧0` | Workspace 1–10 / send window there |
| `⌥q/w/e/r/t` / `⌥z/x/c/v/b` | Workspace 1–5 / send window there |
| `⌘⇧y/u/i/o/p` | Close / new Alacritty, Zen, Finder, Obsidian window |
| `⌘⇧s` / `⌘⇧d` | Fullscreen / float toggle |
| `⌘,` `⌘.` `⌘⌃h/l` `⌘[` `⌘]` | Focus prev/next, move slot |
| `⌘r` / `⌘⇧r` | Resize ±50 |
| `⌥g` | Toggle focused container orientation |
| `⌘⇧g` | `split vertical` (next window lands below) |
| `⌘⌥⇧h/j/k/l` | `join-with` (nest with neighbour) |
| `⌃⌘R` | Flatten workspace tree |
| `⌘⇧;` | Service mode (bare keys; `esc` exits) |

## Setup / recovery

- `brew install --cask nikitabobko/tap/aerospace`, grant Accessibility.
  `start-at-login = true`.
- Edit, then `aerospace reload-config` (auto-reload arms after one manual
  reload).
- If the root flips to stacked, run `aerospace layout --root horizontal` —
  flattening alone does not reset orientation.
- Debug: `aerospace list-workspaces --all`, `aerospace list-windows --all`,
  `aerospace config --config-path`.