---
name: open-project
description: Make a project on this computer usable from the phone, with `rc-open NAME`. Triggers - "open <project>", "open X on my laptop", "start X for the phone", "close X", "which projects are open", a project asked for from the phone that has no session.
---

Goal: the project shows up in the owner's phone app, ready for a session. They
are usually on the phone and cannot type in a terminal here.

```bash
rc-open NAME          # NAME as the owner said it; case and spaces do not matter
rc-open --stop NAME
rc-open --list
```

- `rc-open` prints the name to look for on the phone, and a link. Pass both on.
- Several or no matches: it lists them and does nothing. Ask which one.
- Not trusted: only the owner can answer Claude Code's trust question, at this
  computer. Pass on the command it prints. Never answer the question, and never
  write the setting (`hasTrustDialogAccepted`) yourself.
- `--stop` ends the sessions running in that project. If this session is one of
  them, say so before running it. It refuses a server that `rc-open` did not
  start; leave that one running.
- "Open X" about a file, an app or a web page is not this.
