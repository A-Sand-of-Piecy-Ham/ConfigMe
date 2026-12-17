# Dependencies apt cannot provide

Everything here is installed outside the system package manager, either because
the distro version is too old to be useful or because the thing is not a Linux
package at all. `install.sh --doctor` checks for each of these.

## kitty

Only needed with the `kitty` feature on (off by default).

Ubuntu 24.04 ships 0.32.2, which is well behind. The graphics protocol is the
reason kitty is here at all, so running a current build matters.

```bash
curl -L https://sw.kovidgoyal.net/kitty/installer.sh | sh /dev/stdin
```

Installs to `~/.local/kitty.app`, no root required. `install.sh` then writes the
launcher wrapper and the desktop entry.

### kitty terminfo

kitty sets `TERM=xterm-kitty` and points `TERMINFO` at its own bundled copy.
That works inside kitty but breaks anything not inheriting that variable --
including a tmux server started from a context without it. Copy it into the
user database so it resolves unconditionally:

```bash
mkdir -p ~/.terminfo && cp -r ~/.local/kitty.app/share/terminfo/* ~/.terminfo/
```

### Start Menu entry (WSL only)

WSLg generates a Windows shortcut for every `.desktop` entry that is
`Terminal=false` and `NoDisplay=false` -- but only from the XDG default data
dirs, `/usr/local/share:/usr/share`. `~/.local/share/applications` is never
scanned. `install.sh` stages the entry and prints this:

```bash
sudo cp ~/.config/kitty/kitty.desktop.staged /usr/share/applications/kitty.desktop
```

## Neovim

AstroNvim v6 requires Neovim >= 0.11 and refuses to start below it. Debian,
Ubuntu LTS and Raspberry Pi OS all package something older, so `apt install
neovim` produces a binary that exists but cannot run this config -- which is
worse than none, because it satisfies every "is nvim installed" check.

`install.sh` handles this automatically: it compares the installed version
against the minimum and, when short, downloads the official release tarball for
the machine's architecture into `~/.local/nvim`, then links
`~/.local/bin/nvim`. Since `~/.local/bin` precedes the system path via
`bash/common.sh`, the new build wins without touching the distro package.

Assets are selected by `uname -m`:

| Platform | Asset |
|---|---|
| Linux x86_64 | `nvim-linux-x86_64.tar.gz` |
| Linux aarch64 / arm64 | `nvim-linux-arm64.tar.gz` |
| macOS arm64 | `nvim-macos-arm64.tar.gz` |

**32-bit ARM has no official build.** A Raspberry Pi running the 32-bit OS
(`uname -m` reports `armv7l`) cannot use this path; the options are a 64-bit OS
reinstall, building Neovim from source, or leaving that machine on a stock
config. `install.sh` says so rather than failing obscurely.

The install replaces `~/.local/nvim` wholesale rather than extracting over it,
because leftover files from an older tree shadow the new ones and produce
failures that read like config bugs.

### lazy-lock.json on a secondary machine

lazy.nvim rewrites `nvim/lazy-lock.json` on install, update and clean, so a
fresh machine dirties it as soon as plugins are set up. That is normal.

What is not normal is committing it from there. The file is regenerated from
what is *installed*, and `lock.lua` drops any entry whose plugin is not
installed on this machine rather than preserving it. So if a plugin fails to
build -- a treesitter parser on ARM, anything needing a compiler -- committing
that machine's lock silently removes its pin everywhere else.

Treat the primary machine as authoritative for the lock, as with everything
else here. Elsewhere:

```bash
git checkout -- nvim/lazy-lock.json      # discard this machine's churn
```

To make a secondary machine match the locked versions rather than resolve its
own, use `:Lazy restore`, which checks out the commits in the lockfile.
`:Lazy sync` and `:Lazy update` are what move off them.

`install.sh --doctor` reports a dirty lock, and distinguishes ordinary version
bumps from dropped entries -- deletions are the ones that matter.

## bottom and lazygit

Neither is in Ubuntu 24.04's archive. AstroNvim only creates their mappings
when the binary is on PATH at startup: bottom (`btm`) gives `<Leader>tt`,
lazygit (optional) gives `<Leader>gg` and `<Leader>tl`. `--doctor` checks both.

```bash
# bottom -- the unversioned tarball, so latest/download resolves
arch=$(uname -m)   # x86_64, or aarch64 on the Pi
curl -sL "https://github.com/ClementTsang/bottom/releases/latest/download/bottom_${arch}-unknown-linux-gnu.tar.gz" \
    | tar -xz -C ~/.local/bin btm

# lazygit -- asset names carry the version, so look it up first
v=$(curl -s https://api.github.com/repos/jesseduffield/lazygit/releases/latest | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p')
la=$([ "$(uname -m)" = aarch64 ] && echo arm64 || echo x86_64)
curl -sL "https://github.com/jesseduffield/lazygit/releases/download/v${v}/lazygit_${v}_linux_${la}.tar.gz" \
    | tar -xz -C ~/.local/bin lazygit
```

## Nerd Font

AstroNvim's statusline and file tree, and the tmux status line, use glyphs no
stock font carries. Without one you get tofu boxes rather than an error.

```bash
curl -fsSLo /tmp/JetBrainsMono.zip \
  https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
mkdir -p ~/.local/share/fonts/JetBrainsMonoNerdFont
unzip -o /tmp/JetBrainsMono.zip -d ~/.local/share/fonts/JetBrainsMonoNerdFont
fc-cache -f
```

`kitty/kitty.conf` asks for `JetBrainsMono NF` by name.

## wsl-notify-send (WSL only)

Produces a real Windows toast rather than a Linux popup floating over the
desktop. kitty's own notification path speaks D-Bus, so `kitty.conf` uses the
`command` action to call this instead; `install.sh` writes that local include
only when the binary is present.

Download `wsl-notify-send_windows_amd64.zip` from
<https://github.com/stuartleeks/wsl-notify-send/releases> and put the `.exe` in
`C:\Users\<you>\AppData\Local\Microsoft\WindowsApps`, which is already on the
Windows PATH and user-writable, so no PATH edit is needed and WSL resolves it
by name.

## tectonic

*Only needed with the `diagrams` feature on (features.md).*

LaTeX engine used by snacks.image to render math. Not packaged for Ubuntu
24.04. A static binary from the release page is enough:

```bash
curl -fsSL https://github.com/tectonic-typesetting/tectonic/releases/latest \
  | grep -oP 'href="\K[^"]*x86_64-unknown-linux-gnu[^"]*\.tar\.gz' | head -1
# download, tar xzf, then:
install -m755 ./tectonic ~/.local/bin/tectonic
```

The first compile downloads its TeX bundle over the network, so it is slow once
and fast afterwards. No system TeX installation is involved.

## mmdc (mermaid-cli)

*Only needed with the `diagrams` feature on (features.md).*

Renders Mermaid diagrams for snacks.image. An npm package, not a system one:

```bash
PUPPETEER_SKIP_DOWNLOAD=true npm install -g @mermaid-js/mermaid-cli
```

`PUPPETEER_SKIP_DOWNLOAD` matters. mermaid-cli drives a headless browser
through puppeteer, which by default downloads its own Chromium -- around
150MB, on top of the Chrome already installed here. Skipping it leaves
puppeteer with no browser to find, and it fails at launch rather than falling
back, so `bash/common.sh` exports `PUPPETEER_EXECUTABLE_PATH` pointing at the
system Chrome. Without that variable `mmdc` errors out; with it, it works
with no further configuration.

Note that npm's global prefix here is inside the nvm-managed node
(`~/.nvm/versions/node/<version>`), so `mmdc` disappears if you switch node
versions with nvm and has to be reinstalled for the new one.

## Diagnosing mason failures

Mason reports only `<tool>: failed to install` per package. The cause is in
`:MasonLog` (`~/.local/state/nvim/mason.log`), and it is usually a missing
prerequisite rather than anything about the tool.

Failures cluster by how the tool is packaged, which is the fastest way to read
a list of them:

| Failing set | Likely cause |
|---|---|
| typescript-language-server, eslint-lsp, bash-language-server, astro-language-server | no `npm` on PATH -- these are npm packages |
| clangd, and other zip-packaged tools | `unzip` missing |
| nginx-language-server, ruff, basedpyright | system python has no `venv` |
| codelldb, selene, clangd on ARM | no prebuilt binary for the architecture |

The python one is the subtle case. Mason runs the **system** interpreter, so a
uv- or pyenv-managed `python3` earlier on PATH having `venv` proves nothing:

```bash
python3 -m venv /tmp/x        # works   (~/.local/bin/python3, uv)
/usr/bin/python3 -m venv /tmp/x   # fails (needs python3-venv)
```

`install.sh --doctor` checks `unzip`, `npm` and the system python's `venv`
directly, so this class of failure surfaces without reading the log.

### Do not duplicate what an astrocommunity pack installs

The imported packs install their own tooling and gate it by architecture:
`pack.cpp` adds `codelldb` always and `clangd` only when not linux-arm,
`pack.lua` adds `lua-language-server` and `stylua` always and `selene` only
when not aarch64, `pack.rust` adds `codelldb`.

Naming any of those in `mason.lua` as well overrides the gate and forces a
mason install on ARM, where no upstream build exists. Verified by unzipping the
releases: selene's `linux` asset is `ELF 64-bit x86-64`, and clangd publishes
no ARM build either. On ARM, `pack.cpp` instead expects `clangd` on PATH, so
install the distro package there (`apt install clangd`).

Architecture is the one it cannot fix: several mason tools ship x86_64 binaries
only, and on ARM they will keep failing. Those are worth removing from
`ensure_installed` on that machine rather than retrying every start.

## tmux plugins

`tpm` is cloned by `install.sh`. The plugins themselves are not:

```
prefix + I
```

The prefix is `C-Space`. Until this runs, `tmux-resurrect` and
`tmux-continuum` are inert config -- session restore silently does nothing.

## Claude Code MCP servers

Registered in `~/.claude.json`, which cannot be symlinked into this repo: it
also holds per-project session state that changes constantly. Recorded here so
the set is reproducible on a new machine.

Currently registered: `context7`, `chrome-devtools`.

`filesystem` and `sequential-thinking` were removed on 2026-11-10. Neither had
been called in 33 saved sessions. `filesystem` duplicated the built-in file
tools, and `sequential-thinking` gives a model a tool for writing numbered
thoughts, which current models do without one. Each also started an `npx`
process with every session.

`fetch` and `memory` were removed. `fetch` duplicated the built-in `WebFetch`,
which is strictly better -- it takes a prompt and answers against the content
rather than returning the whole page -- and it launched through `uvx`, spinning
a Python environment per call. `memory` had never written a store file, and its
ground is covered by auto memory and AdaptiveDesign's always-loaded rules.

### github (optional, off by default)

Agents use the `gh` command. The server was turned off on 2026-12-16: no
session had called it in 30 days, and its tool names and instructions cost
every session about 900 tokens at the start. To turn it on:

```bash
claude mcp add github -s user -- ~/.local/bin/github-mcp
```

`bin/github-mcp` reads `gh auth token` at launch rather than storing a
Personal Access Token in `~/.claude.json`. The documented alternatives are a
PAT pasted into config, or Docker -- which is unusable here while the engine
returns 500s from a CLI/engine version mismatch. Reading from `gh` also means
the credential rotates when `gh` refreshes, and revoking `gh` revokes this.

That token carries `repo` scope, so the server can write to repositories. The
never-push-without-asking rule binds it exactly as it binds `git`.

### chrome-devtools

```bash
claude mcp add chrome-devtools -s user -- npx -y chrome-devtools-mcp@latest \
  --executablePath /usr/bin/google-chrome \
  --isolated \
  --usageStatistics false \
  --performanceCrux false
```

Four flags worth explaining:

- `--executablePath` for the same reason mermaid-cli needs
  `PUPPETEER_EXECUTABLE_PATH`: the server drives Chrome through puppeteer, and
  pointing it at the installed browser avoids a redundant download.
- `--isolated` uses a temporary profile that is cleaned up afterwards, so an
  agent driving the browser never touches the real Chrome profile, its cookies
  or its logged-in sessions.
- `--usageStatistics false` opts out of Google's usage collection, which is
  on by default.

- `--performanceCrux false` stops the performance tools sending trace URLs to
  Google's CrUX API. This is separate from `--usageStatistics`: that one is tool
  telemetry, this one is the URLs themselves, and it would include localhost,
  internal hosts, and any token or id sitting in a path or query string.

  What is given up is real-user field data to compare a local trace against,
  which is genuinely useful — lab numbers on a fast machine with no extensions
  routinely disagree with what users see. But CrUX only holds data for origins
  with enough real traffic to be statistically meaningful, so for localhost,
  internal tools, and personal projects the URL is transmitted and nothing comes
  back. The trade is only worth reversing when profiling a high-traffic public
  site, and then only for that work.

  Both `--performanceCrux false` and `--no-performance-crux` parse. The startup
  banner prints a CrUX notice when it is enabled and omits it when disabled,
  which is how to confirm the flag took.

### Why playwright was removed

The playwright MCP server was registered alongside this one and was almost
entirely redundant: 20 of its 24 tools had a direct chrome-devtools
equivalent, covering the whole interaction and inspection surface. What
chrome-devtools adds -- `performance_start_trace`, `performance_stop_trace`,
`performance_analyze_insight`, `lighthouse_audit`, `take_heapsnapshot` and
`emulate` -- playwright had no counterpart for, making chrome-devtools close
to a superset.

It was also pointed at `PLAYWRIGHT_MCP_CDP_ENDPOINT=http://localhost:9222`,
which expects a Chrome already running with remote debugging on that port.
Nothing listens there by default, so it only worked when such a Chrome had
been started by hand.

Note that the playwright MCP *server* is unrelated to the playwright npm
*library*. Removing the server does not affect any project's tests; a project
that tests with Playwright depends on the library and is unaffected.

The one real capability lost is non-Chrome browsers: playwright can drive
Firefox and WebKit, chrome-devtools is Chrome-only. If Firefox coverage
becomes necessary, re-adding is one command:

```bash
claude mcp add playwright -s user -- npx -y @playwright/mcp@latest
```

Note the omitted CDP endpoint -- without it the server launches its own
browser rather than requiring one on port 9222.

## Language toolchains

Deliberately not managed here, since each has its own version manager and
pinning them in a dotfiles repo fights those tools:

- Node: `nvm` (`bash/bashrc.linux` sources it)
- Rust (only with the `rust` feature on): `rustup`, the exception here --
  `./install.sh` installs it on Linux when missing, with a stable default
  toolchain and the `rust-src` and `rust-analyzer` components. Neither is in
  the default profile: rust-src gives std-library completion, hover and
  go-to-definition, and nvim runs the toolchain's own rust-analyzer so that
  projects pinned to an older toolchain still get a server that supports it.
  An existing rustup, apt's included, is used as is; a distro `cargo`/`rustc`
  ahead of it on PATH is not (`--doctor` flags it). It does not update the
  toolchain: `rustup update` when you want to.
- Python: `uv`
- Java (only with the `java` feature on): a JDK **21 or newer** -- jdtls
  refuses anything older. On Ubuntu 24.04 that is
  `sudo apt install openjdk-21-jdk-headless`; where the distro has no 21,
  SDKMAN! (`sdk install java 21-tem`). Kept out of `apt.txt` because
  `--install-deps` installs in a single apt call, and one package the
  distro lacks would fail all of them.
