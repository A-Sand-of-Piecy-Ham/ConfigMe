# Rules for agents

ConfigMe is the owner's dotfiles: tmux, kitty, nvim, bash, git, ccache,
WezTerm and the rest, linked into place by `install.sh` (WSL/Linux) and
`install.ps1` (Windows). For editing one of those configs, load the
`dotfiles-change` skill; this page covers how a change lands.

The Claude configuration used to live here. It moved to AdaptiveDesign
under a frame finished on 2026-11-11; the design, the milestones and their
log are in `docs/archive/` for history only, and nothing there is live.

## How a change lands

1. Work in a worktree on a feature branch from `main`. Other sessions may
   be working in this repo at the same time, and two in one directory
   overwrite each other.

   ```
   git worktree add .claude/worktrees/<topic> -b <topic> origin/main
   ```

   If `git rev-parse --git-dir` already prints a path with `/worktrees/` in
   it, your session started in one: stay, and only make the branch.
2. Change files with the Edit and Write tools, not `sed`, a script or a
   shell redirect: the owner reads the diff. Moves and deletions are
   `git mv` and `git rm`.
3. Run `scripts/test` (or the cases your change touches) before
   committing. Say in the commit or PR what was not run.
4. Record decisions, open work and finished work in `docs/PROJECT_LOG.md`.
5. Commit on the branch, push it, and open a PR to `main`. Never commit on
   or push `main`, and never force-push.

## Project rules

- **Never run an installer against the real home.** Not `install.sh`, not
  `install.ps1`, not AdaptiveDesign's, not with a flag that sounds harmless
  (`--doctor` included). `scripts/test` runs them under `env -i` with
  `HOME`, `XDG_CONFIG_HOME`, `CONFIGME_FEATURES` and `ADAPTIVE_DESIGN_DIR`
  in scratch directories and every feature box off except the case's,
  because the installer downloads and installs software when features are
  on. To try something by hand, run one case with `CONFIGME_TEST_KEEP=1`
  and look in the scratch directory it prints. The owner runs the
  installer for real.
- **The Claude configuration is not here.** Rules, skills and hooks live
  in AdaptiveDesign, and `~/.claude` links into that checkout. A change to
  one of them is made there, under that repo's rules. The exceptions are
  the four personal skills in `claude/skills/` (`calendar-check`,
  `todo-capture`, `dotfiles-change`, `open-project`) and this machine's rule in
  `claude/rules/mlrun.md`: they are this repo's, and `install.sh` links
  each into `~/.claude` while its `claude-*` box is on. AdaptiveDesign's
  installer is called with no options.
- **AdaptiveDesign treats this repo as part of itself** (the owner,
  2026-12-11). An AdaptiveDesign session may change ConfigMe as freely as
  AdaptiveDesign: no prior discussion and no `E` trailer, either way
  between the two repos. Changes still land by the route above, and the
  installer rule above still holds.
- **The installer's interface is shared with AdaptiveDesign.** Its flags,
  the environment variables `CONFIGME_FEATURES`, `ADAPTIVE_DESIGN_DIR` and
  `CONFIGME_NO_CLONE`, and the feature box names are what the tests and
  AdaptiveDesign's installer contract rely on. Change one only with the
  owner's agreement, and update `scripts/test` in the same change.

## Commands

| What | Command |
|---|---|
| Every test | `scripts/test` |
| One suite | `scripts/test delegate` (or `removed`) |
| One test, with its output | `scripts/test <case>`, e.g. `scripts/test links_made`; add `CONFIGME_TEST_KEEP=1` to keep its scratch home |
| Against an unmerged AdaptiveDesign branch | `CONFIGME_TEST_AD_SOURCE=<its worktree> scripts/test delegate` |

The `delegate` suite installs from a clone of the AdaptiveDesign checkout
beside this repo's main checkout, at its HEAD commit. `install.sh --doctor`
exits non-zero in a test's scratch home (no fonts, no tmux plugins); the
tests read only its `claude` section.
