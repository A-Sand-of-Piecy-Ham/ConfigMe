# Windows install

Run the PowerShell installer from the Windows clone:

```powershell
.\install.ps1
```

It honours [features.md](../features.md) like `install.sh` does, with the
per-machine override at `%USERPROFILE%\.config\configme\features.md` -- the
same path Neovim reads there. On Windows that decides whether `.wezterm.lua`
and the Claude Code files are linked; WezTerm is off by default, so tick it in
the override on a machine that uses it.

The Claude Code files are mostly not linked by this script. With `claude` on,
it clones AdaptiveDesign beside this checkout if it is absent and runs that
repo's `install.ps1`, which makes the links. Then it junctions the three
personal skills in `claude\skills` whose `claude-*` boxes are on into
`%USERPROFILE%\.claude\skills`; see the main
[README](../README.md#claude-code-adaptivedesign).

It runs without elevation. Developer Mode (Settings > System > For developers)
improves the result but is not required -- the script probes for symlink
permission and adapts.

## Three link mechanisms

Chosen per target rather than uniformly:

| Target | Mechanism | Why |
|---|---|---|
| directories (`nvim`, `bash`) | junction | Reads identically to a symlink but needs no privilege, so these keep working even if Developer Mode is later turned off. A symlink buys nothing here. |
| `.bashrc`, `.bash_profile`, `.wezterm.lua` | symlink, falling back to a shim | Read-only from the consumer's side, so transparency is a pure win, and it drops any dependency on include syntax. |
| `.gitconfig` | `[include]` shim, always | Git writes config by write-and-rename, which would replace a symlink with a regular file and silently strand the mirror. |

## Traps

- **`git config --global ...` appends to the shim**, after the `[include]` line,
  so it overrides the repo value and is not tracked. That is correct for
  machine-local settings, but it is not obvious.

- **Never remove a junction with `Remove-Item -Recurse`.** PowerShell 5.1
  follows the junction and deletes the *target* -- the repo itself. Use
  `(Get-Item x -Force).Delete()` or `fsutil reparsepoint delete`.

- **`install.ps1` must stay pure ASCII.** PowerShell 5.1 decodes a `-File`
  script as Windows-1252, so a UTF-8 em dash arrives as a smart quote and the
  script fails to parse.

## Why the installer calls CreateSymbolicLinkW

PowerShell 5.1's `New-Item -ItemType SymbolicLink` omits the
`ALLOW_UNPRIVILEGED_CREATE` flag that Developer Mode unlocks, so it reports a
privilege error on a machine that in fact has the privilege. The installer
P/Invokes `CreateSymbolicLinkW` directly instead.

## Remote Control in WSL

Remote Control started on Windows serves Windows only. To reach the WSL
setup from claude.ai/code or the mobile app, register a logon task once:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\register-rc-task.ps1
```

That serves one folder. For each further project, trust the folder (run
`claude` in it once), then register a task of its own:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\windows\register-rc-task.ps1 -Directory '~/projects/NAME' -Name eledion-NAME -OnDemand
```

A task first runs at the next logon; `Start-ScheduledTask` starts it now.

A project that is needed only now and then does not need a task. In WSL,
`rc-open NAME` starts a server for it on request, `rc-open --stop NAME` stops
that server, and `rc-open --list` shows every project and which ones still have
to be trusted. It works from any Claude session on the machine, so "open NAME"
from the phone is enough while one server is on. A server started this way is
not restarted when it exits, and does not come back at logon.

The script is separate from `install.ps1`; its parameters and removal are in the
script's header.

## Two checkouts

The WSL checkout is the source of truth and the Windows checkout is a read-only
mirror -- see the main [README](../README.md#two-checkouts-one-source-of-truth)
for why, and for the sync flow.
