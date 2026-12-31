# Project log

Decisions made, what is still to do, and what has been finished. Newest
first within each section.

## Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-11-11 | History rewritten, on the owner's word: an employer email address on twenty commits and in two old versions of `git/config` became the personal one, and `claude/memory/dotfiles.md` is gone from every commit | It named employer-internal projects, and this repo is public. Every commit id changed: an id quoted in a doc before this date is the old one, so find the commit by its subject. GitHub still serves the old commits through the refs of PRs #1 and #2 until its support removes them |
| 2026-11-11 | The tests drive the installer under `env -i` in scratch homes, with shims that block downloads and `sudo`, and install AdaptiveDesign from a local clone, never from GitHub | Nothing a test does may reach the real home or the network. The GitHub clone path is left to the owner (TODO below) |
| 2026-12-05 | The split's frame is retired: `frame/split` deleted, `scripts/check` removed, `SPLIT.md`, `frame.toml` and the frame's row log moved to [archive/](archive/); `scripts/test` stays as the installer's regression suite; changes land by feature branch and PR to `main` | The frame finished at Checkpoint C on 2026-11-11 and everything on `frame/split` was merged, but `AGENTS.md` still sent agents to that branch |
| 2026-12-05 | Git answers GitHub HTTPS auth through `gh auth git-credential`, not `url.insteadOf` to SSH | Same fix for the username prompt, without rerouting every plugin manager's clone through the SSH key and port 22 |
| 2026-11-11 | The Claude configuration moves to AdaptiveDesign; ConfigMe's installer clones it beside this repo and calls its installer | Owner's call. Details and reasons in [archive/SPLIT.md](archive/SPLIT.md) |

## TODO

- No test runs M1's clone of AdaptiveDesign from GitHub: every case sets
  `CONFIGME_NO_CLONE=1`. The owner checks it on a fresh machine.
- `install.ps1` ran on the Windows side on 2026-11-11 with
  `CONFIGME_NO_CLONE=1` and AdaptiveDesign cloned beside it by hand: exit
  0, 36 Claude links. Its clone from GitHub is as untested as
  `install.sh`'s. What the run showed about AdaptiveDesign's installer is
  in that repo's project log.

## Done

- 2026-12-30: `bin/rc-open` opens a project for Remote Control on request, and
  the `open-project` skill (box `claude-rc-open`) leads a session to it. The
  server is a transient systemd user unit: it does not end with the session
  that asked, inherits none of its environment, and is recognised by its unit
  name, so `--stop` cannot reach a server started another way. An untrusted
  folder is reported, never trusted by the script. The logon tasks stay as
  they are until the owner has used it.
- 2026-12-23: on git older than 2.36 `install.sh` writes `~/.gitconfig` as a generated copy of `git/config` instead of a link, without the settings that git cannot read (`gpg.format = ssh` needs 2.34, `zdiff3` 2.35, `core.fsmonitor = true` 2.36); below 2.34 commits are unsigned. The generated file is marked on its first line, refreshed by a rerun, and turned back into the link once git is new enough. `install.ps1` is unchanged: it includes `git/config` through a shim, so it would hit the same error on a Windows git older than 2.34, which Git for Windows rarely is.
- 2026-12-23: `windows/register-rc-task.ps1` registers one task per project
  (`-Directory`, `-Name`, `-OnDemand`), because one Remote Control server
  serves one folder.
- 2026-12-22: `windows/register-rc-task.ps1` starts Remote Control in WSL
  at Windows logon. A headless launch was checked; the task has not yet
  been seen to run across a real logon.
- 2026-12-11: claude-mlrun box: claude/rules/mlrun.md linked into
  ~/.claude/rules (heavy jobs under mlrun after the 2026-12-11 WSL OOM);
  AdaptiveDesign may change this repo as part of itself; links_made test
  updated for AD's managed CLAUDE.md block
- 2026-12-05: nvim: <Leader>yi and right-click 'Copy image' put an image
  file on the clipboard as image data (copy_image.lua). Tested on WSL
  headless: <cfile> resolution, the copy (read back 1950x750 from the
  Windows clipboard) and the menu entry's enable/disable. Not tested:
  neo-tree node, macOS, Wayland, X11, native Windows.
- 2026-12-05: the split's frame retired (see Decisions); `AGENTS.md`
  rewritten for ordinary branch-and-PR work.
- 2026-12-05: `git/config` hands GitHub HTTPS auth to `gh`; `--doctor`
  warns when `gh` is missing or logged out.

- 2026-11-11: M3, `claude/`, `github-templates/` and the Claude hooks in
  `bin/` removed: they live in AdaptiveDesign now. Both installers always
  pass `--include core` (`-Include core`) ahead of the boxes' includes. The
  README says where the Claude configuration lives and how it is fetched.
- 2026-11-11: M2, `install.ps1` delegates its claude section to
  AdaptiveDesign's `install.ps1` the same way, with `-Include` per
  `claude-*` box. Unrun: no PowerShell here; read at Checkpoint C and tried
  by the owner on Windows.
- 2026-11-11: M1, `install.sh` delegates its claude section to
  AdaptiveDesign: clones it beside this repo, runs its `install.sh` with one
  `--include` per `claude-*` box, and the doctor shows its `--check`. Three
  new boxes in `features.md`: `claude-calendar`, `claude-ticktick`,
  `claude-dotfiles`.
- 2026-11-11: T, the oracle: `scripts/test` with the `delegate` and
  `removed` suites, and the `AGENTS.md` slots filled.
- 2026-11-11: frame written.
