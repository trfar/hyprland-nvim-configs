# Neovim Workflows

How each part is actually used. "Basic" and "advanced" are beginner-skewed:
barely-used plugins get only a basic section. Full reference: [keys.md](keys.md).

## Daily loop

1. `nvim file` (or `-` and pick from the explorer).
2. Edit. `:w` — lua / rust / c / cpp / python format themselves on save.
3. Gutter `+ ~ _` marks git changes: `]c` jumps, `<Space>hs` stages the hunk.
4. `<Space>gg` opens lazygit to commit / push.

## Telescope — the finders

`<Space>s` is the search prefix; pause and the menu lists the rest.

| Key | Finds |
| --- | --- |
| `<Space>sf` / `sg` / `sw` | files / grep project / word under cursor |
| `<Space>s.` / `sc` | recent files / vim commands |
| `<Space><Space>` | already-open buffers |

In any picker: type to filter, Enter opens, `Esc` closes, `?` lists its keys.
Advanced: `<Space>s/` grep open files · `<Space>/` find in this buffer ·
`<Space>sh` help · `<Space>sk` keymaps · `<Space>sd` diagnostics ·
`<Space>sr` resume last picker · `<Space>sn` files in this config.

## LSP + completion

Servers install themselves via mason and attach automatically. Completion
is blink.cmp: type, `Enter` accepts, `Tab` / `<S-Tab>` jump snippet fields.

- `grd` definition (`<C-t>` back) · `grn` rename · `gra` code actions ·
  `grr` references · `gri` implementations · `grt` type definition
- `gO` file symbols · `gW` project symbols · `K` hover docs
- Errors: `]d` / `[d` step through (float pops up), `<Space>q` full list
- `<Space>th` toggle inlay hints · `:Mason` browse servers

## Git — gitsigns + lazygit

- Gutter: `+` added, `~` changed, `_` deleted. `]c` / `[c` jump hunks.
- `<Space>hs` / `hr` stage / unstage hunk · `hS` / `hR` whole buffer ·
  `hp` / `hi` preview · `hb` blame · `hd` / `hD` diff vs index / commit
- `ih` is a text object = the whole hunk (`dih` deletes it).
- `<Space>gg` opens lazygit (commit, push, rebase; `?` inside shows keys).

## mini.nvim suite

- **mini.files** — `-` opens it; rename by editing the line, `dd` deletes,
  `y` + `p` copies.
- **mini.surround** — `sd"` delete quotes, `sa(` add parens, `sr"` replace,
  `sf"` / `sF"` find next / previous, `sh"` highlight.
- **mini.ai** — `daa(` deletes around the *next* paren (`aa`/`ii` = next,
  `al`/`il` = last); `g[` / `g]` jump to a bracket's edge.
- **treesitter selection** — `gS` flash-select a syntax node (press again
  to zoom), `an` / `in` parent / child node.
- **mini.statusline** — branch, diagnostics, file info. No keys.

## CodeCompanion — the AI

Needs a local OpenAI-compatible server (default: llama.cpp). The only
plugin with real setup:

1. Set `NVIM_AI_URL`, `NVIM_AI_API_KEY`, `NVIM_AI_MODEL_NAME` in your shell
   config (template: `nvim/.env.example`).
2. Start the inference server.

Then: `<Space>aa` toggles the chat; `v`-select code and `ga` adds it as
context. `<Space>ac` opens the actions menu (explain, fix, generate tests).

## Markdown

- **render-markdown:** `.md` files display rendered while you edit; the
  cursor line flips to raw when you type. Just open the file.
- **markdown-preview.nvim:** `<Space>mp` toggles a GitHub-styled browser
  preview (markdown only).

## The small ones

| Plugin | What you use |
| --- | --- |
| **which-key** | Press a prefix, pause, read the popup. |
| **flash** | `gs` jump anywhere in two keystrokes. |
| **conform** | `<Space>f` format now; automatic on save. |
| **cendre / fidget** | Theme / LSP busy spinner. No keys. |
| **guess-indent, autopairs, treesitter, friendly-snippets** | No keys — tabs, brackets, highlights, snippets just work. |