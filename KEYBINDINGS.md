# Keybindings

Every binding this repo defines or deliberately breaks. Generated from the
configs themselves, not from memory -- if something here disagrees with
behaviour, the config is right and this file is stale.

## Changed from defaults

These three will surprise you, because the default still exists in your muscle
memory and in every tutorial online.

| Was | Now | Why |
|---|---|---|
| tmux prefix `C-b` | **`C-Space`** | `C-b` is vim's page-up, felt both in nvim and in tmux's own vi copy-mode. |
| tmux `prefix l` — last-window | **`prefix a`** | `l` became "select pane right" in the vi-style navigation set. Not moved to `Tab`: tmux-sidebar claims that, and plugin bindings load last and win. |
| kitty `ctrl+shift+e` — open URL | **`ctrl+shift+p` `o`** | TickTick registers `ctrl+shift+e` as a Windows global hotkey. A global hotkey is intercepted by the OS before the focused window sees it, so kitty could never receive the combination -- the binding would look present and silently never fire. |

### A collision `C-Space` does not avoid

`C-Space` was chosen partly to dodge readline's `C-a` (beginning-of-line), which
`C-a` as a prefix would have shadowed. It does dodge that, but it is not
collision-free: **`C-Space` is `set-mark` in readline**, so the prefix shadows
mark-setting in bash and in any other readline program.

In practice this only bites when using mark-and-region editing on the command
line — set a mark, move, then `C-x C-x` or a kill-to-mark. If that is part of
your editing vocabulary, `C-Space` is the wrong prefix and something outside
readline's bindings entirely, such as `C-\` or a function key, would be better.

## tmux

Prefix is **`C-Space`**. Notation below omits it: "`a`" means `C-Space` then `a`.

### Panes and windows

| Key | Action |
|---|---|
| `h` `j` `k` `l` | Select pane left/down/up/right (repeatable) |
| `H` `J` `K` `L` | Resize pane by 5 (repeatable) |
| `\|` | Split horizontally, in the current directory |
| `-` | Split vertically, in the current directory |
| `c` | New window, in the current directory |
| `a` | Last window |

Splits and new windows inherit the current pane's directory rather than the
directory the session was created in.

### Sessions and config

| Key | Action |
|---|---|
| `s` | Session switcher through fzf, in a popup |
| `S` | `choose-tree` — tmux's built-in picker |
| `C-p` | Scratch shell popup, in the current directory |
| `R` | Reload `~/.tmux.conf` |

`R` matters more than it looks: a running tmux server never re-reads its config
on its own, so editing the repo file changes nothing in an existing session
until this runs. `tmux-autoreload` would cover it, but it watches
`~/.tmux.conf`, which is a symlink into this repo, so writes to the target go
unnoticed -- and it needs `entr` installed to do anything at all.

`s` needs `fzf`. `S` always works if it is missing.

### Nested tmux (remote sessions)

The terminal boots into tmux, so tmux on a server is nested inside the local
one and never sees the prefix.

| Key | Action |
|---|---|
| `C-Space` `C-Space` | Send one prefix through to the inner session |
| **`F12`** | **Hand the whole keyboard to the inner session** (no prefix needed) |
| `F12` again | Take it back |

`F12` unsets the outer prefix and switches its key table off, so every
keystroke -- including the remote's own `C-b` -- passes straight through. Use
it for real work on the far side; the double-tap is for one-off commands.

**The whole bar goes grey** while the outer tmux is listening to nothing. It
pairs with `#h` in `status-right`: the outer bar keeps showing this host, the
inner one shows the server.

Setting `status-style` alone does nothing visible: `status-left`, the window
list and `status-right` each hard-code their colours with `#[...]`, so it only
repaints the gaps between them. Every drawn segment is overridden on toggle and
restored with `set -u`.

### Copy mode

vi keys. Enter with `[`.

| Key | Action |
|---|---|
| `v` | Begin selection |
| `y` | Copy selection and exit |
| `C-v` | Toggle rectangle select |
| `Escape` | Cancel (by default only `q` and `C-c` do) |

Copied text reaches the Windows clipboard because `set-clipboard` is `on`.
tmux's default is `external`, which sounds permissive but means the opposite:
tmux sets the terminal clipboard itself while *ignoring* OSC 52 from
applications inside it, so nvim's `"+y` never gets out.

### Owned by plugins

Not defined here, but they will collide with anything you add:

| Key | Plugin |
|---|---|
| `Tab`, `BSpace` | tmux-sidebar |
| `Enter`, `\` | tmux-menus |
| `F` | tmux-fzf |
| `C-s`, `C-r` | tmux-resurrect (save / restore) |
| `I`, `U`, `M-u` | tpm (install / update / uninstall plugins) |

`prefix I` is the one to remember: plugins are not installed until it runs.

## kitty

Hints put a letter on every match on screen; type the letter to pick it.

| Key | Action |
|---|---|
| `ctrl+shift+p` `o` | Open a URL |
| `ctrl+shift+p` `n` | **Open `file:line` in nvim** |
| `ctrl+shift+p` `y` | Copy a path |
| `ctrl+shift+p` `h` | Copy a git hash |
| `ctrl+shift+p` `l` | Copy a line |
| `ctrl+shift+p` `w` | Copy a word |
| `ctrl+shift+p` `u` | Copy a URL |
| `ctrl+shift+p` `f` | Insert a path at the cursor *(kitty default)* |
| `ctrl+shift+u` | Unicode input *(kitty default)* |

`ctrl+shift+p` `n` is the one worth learning: run a build, press it, pick the
error, and the file opens at that line.

It opens through `bin/kitty-nvim` rather than nvim directly. kitty launches the
editor without a shell, so nvim would appear in a bare kitty window beside the
one already running tmux, splitting the workspace in two. The script routes
into the running tmux session instead.

URLs open in the Windows default browser via `wslview`.

## WezTerm

Still installed on the Windows side for Git Bash and PowerShell, though nvim
now runs under kitty.

| Key | Action |
|---|---|
| `ALT+SHIFT+L` | Launcher — WSL+tmux, WSL, Git Bash, PowerShell |

## Neovim

Leader is `<Space>`. Only what this repo defines; AstroNvim's own mappings are
documented upstream.

| Key | Action |
|---|---|
| `<Leader><Leader>a` | Harpoon: add file |
| `<Leader><Leader>m` | Harpoon: toggle menu |
| `<Leader><Leader>1`..`4` | Harpoon: jump to slot |
| `<Leader><Leader>s` | Harpoon: search with Telescope |
| `<Leader>us` | Toggle spellcheck — shows/hides `harper_ls` diagnostics; the server stays running, so toggling on is instant rather than a cold restart |
| `<Leader>lR` | LSP references in Telescope |
| `<Leader>lp` | Live preview: start (HTML/CSS/JS, opens a browser) |
| `<Leader>lP` | Live preview: stop |
| `<Leader>gv` | Diffview (which-key group) |
| `<Leader>yi` | Copy the image under the cursor to the clipboard as image data (neo-tree node, an open image buffer, or a path in the text), ready to paste into a browser or document. Also **right-click → Copy image**, enabled only over an image. WSL/Windows, macOS (PNG/JPEG), Wayland, X11 |
| `+` / `-` / `=` | In an image buffer: zoom in, zoom out, reset. Overrides `+`, `-` and `=` there, which do nothing useful in an image |

All of the above carry a `desc`, so which-key lists them when you hold the
prefix.

### Not defined here, but worth knowing

| Key | Action |
|---|---|
| `gf` | Open the file path under the cursor, relative to the current file -- the way to follow an HTML `href`/`src`, since `gd` does not |
| `<C-S>` *(insert)* | Signature help. The float shows documentation, and **`<C-s>` inside it cycles overloads** with an `(n/total)` counter |

Both are Neovim defaults, not something this repo sets; they are listed because
nothing in the UI advertises them. `<C-S>` is especially easy to miss:
which-key does not surface insert-mode control bindings, and the mapping
carries no `desc`. It is also the reason blink.cmp's passive signature window
is left disabled — that one shows only the active signature and cannot cycle.

### LaTeX (vimtex)

Only present with the `latex` feature on -- it is off by default; see
[features.md](features.md).

vimtex's own defaults on `<LocalLeader>`, which is `,` here. They are not
defined by this repo; they are listed because they are the whole interface to
compiling and viewing. which-key shows descriptions for all of them under `,l`.

| Key | Action |
|---|---|
| `,ll` | Start/stop continuous compile -- latexmk then rebuilds on every save |
| `,lv` | View the PDF in zathura, scrolled to the cursor's line |
| *ctrl+click* in zathura | Jump back to that line in Neovim |
| `,le` | Errors and warnings in the quickfix list |
| `,lt` | Table of contents |
| `,lk` | Stop the compiler |
| `,lc` | Remove auxiliary files (`.aux`, `.log`, ...) |
| `i$` / `a$` | Text object: inside / around math |
| `ie` / `ae` | Text object: inside / around an environment |
| `ic` / `ac` | Text object: inside / around a command |
| `dse` / `cse` | Delete / change the surrounding environment |
| `ts$` | Cycle inline, display, and numbered math |
| `[[` / `]]` | Previous / next section |

Formatting is the usual `<Leader>lf`, which runs through texlab to tex-fmt.

## Shell aliases

Not keybindings, but the other half of the kitten setup. Defined in
`bash/common.sh`, guarded on `kitten` being present.

| Command | Does |
|---|---|
| `icat FILE` | Render an image in the terminal |
| `hgrep PATTERN` | ripgrep with clickable OSC 8 hyperlinks |
| `kdiff A B` | Side-by-side diff; renders changed images |
| `... \| clip` | System clipboard; works over SSH |
| `ssh HOST` | `kitten ssh` — carries kitty's terminfo to the remote host |
| `git kdiff` | The diff kitten as a git difftool |

`ssh` is only shadowed when `TERM=xterm-kitty`, so it behaves normally
elsewhere.
