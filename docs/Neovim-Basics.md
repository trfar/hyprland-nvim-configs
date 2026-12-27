# Neovim Basics

**One rule first:** press a prefix (usually `<Space>`) and pause — which-key
shows everything it starts. You never memorize a flat list. Full reference:
[keys.md](keys.md) (regenerate with `scripts/keys.sh`).

## What this preset changes

- `jk` / `kj` exit insert mode. Terminal buffers: `Esc` `Esc` or `jk`.
- Arrows are disabled — they print "Use h to move!!" until `hjkl` is automatic.
- `-` opens the mini.files explorer (an editable buffer: edit a line to
  rename, `dd` to delete). `q` closes it; `<C-v>` / `<C-x>` open in a
  vertical / horizontal split.

First loop: `-` → navigate → open → edit → `:wq`. Everything else is stock:
`i` / `a`, `u`, `:w`, `:q`, `/` `n` `N`.

## Moving and files

| Key | Moves |
| --- | --- |
| `w` / `b` / `e` | next / previous word / word end |
| `0` / `$` | line start / line end |
| `gg` / `G` | file top / bottom |
| `H` `M` `L` | top / middle / bottom of screen |
| `f{char}` | to next `{char}` (`F` backwards, `t{char}` one before) |
| `{` / `}` | previous / next paragraph |
| `gs` | **flash jump** — letters appear on targets, press one to teleport |

- `<Space><Space>` fuzzy-pick open files · `:b name` jump by name · `:ls` list
- Splits: `:vs` / `:sp`, `<C-h/j/k/l>` to focus, `:q` to close

## Editing

- **Search:** `/pattern`, `n` / `N`, `Esc` clears, `*` searches the word
  under the cursor.
- **Visual:** `v` charwise, `V` linewise, then `y` / `d` / `c`.
- **Delete:** `x` char · `dd` line · `d$` to end of line · `d(` to the
  previous `(` · `di"` inside quotes.
- **Copy / paste:** `y` + motion (`yy` = line) · `p` after · `P` before.
- **Change** = delete + insert: `cw` word, `cc` line, `C` to end of line.
- **Text objects** pair with any operator: `i"` inside quotes, `a"` around,
  `ip` paragraph, `ib` braces. `daa"` deletes around the *next* quote.
- **Surround:** `sd"` delete quotes, `sa(` add parens, `sr"` replace them.

## High leverage

- **LSP** (attaches automatically): `grd` definition (`<C-t>` back), `grr`
  references, `grn` rename, `gra` code actions · `]d` / `[d` next/previous
  error · `<Space>q` full list.
- **Find:** `<Space>sf` files · `<Space>sg` grep project · `<Space>/`
  fuzzy-find in this file.
- **Git:** gutter `+ ~ _` marks changes · `]c` / `[c` jump between them ·
  `<Space>hs` stage hunk · `<Space>gg` lazygit.
- **Format:** `<Space>f` (automatic on save for lua / rust / c / cpp / python).
- **AI:** `v`-select, `ga` adds it to the chat (`<Space>aa`).

Next: [Neovim-Workflows.md](Neovim-Workflows.md) (plugin by plugin);
window manager: [Hyprland-Basics.md](Hyprland-Basics.md).