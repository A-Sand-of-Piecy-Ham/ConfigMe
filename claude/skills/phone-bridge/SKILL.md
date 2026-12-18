---
name: phone-bridge
description: Reach the owner's Android phone from the PC - ssh into its Termux, run adb there for logs. Triggers - "phone", "ssh phone", "Termux", "on my phone", "Android logs", "logcat", "adb", "is the phone on", "phone bridge", a task that must run on or read from the phone.
---

## What the bridge is

The phone (Samsung, Android, Termux) runs sshd only while the owner has
switched the **phone bridge** on. Its code and install steps are in
`~/projects/termux-config` (GitHub `A-Sand-of-Piecy-Ham/termux-config`).
The PC reaches it over Tailscale as `ssh phone`, a host block in
`~/.ssh/config.local` (template: `ssh/phone-host.example` there).

## Check it is on before planning work there

```bash
ssh -o ConnectTimeout=8 phone phone-bridge status
```

- Prints `bridge: on`, sessions and idle minutes: go ahead.
- Times out or refuses: the bridge is off (or Tailscale is down on one
  side). **You cannot turn it on from the PC.** Ask the owner to tap the
  **SSH-Bridge** widget on the phone, then check again. Do not retry in a
  loop.

## Idle auto-off

With no SSH session for 30 minutes (`IDLE_MIN` in the phone's
`~/.config/phone-bridge/config`) the bridge stops sshd and releases the
wake lock. So:

- A long job on the phone: start it with `ssh phone phone-bridge hold
  <minutes>` sized to the job, so the bridge stays on with no session open.
  Otherwise it may outlive the bridge, and you will not reach it again.
- With no session open and the battery at 15% or below, unplugged, the
  bridge turns off at once, hold or not.
- The `Host phone` block sets `ControlPersist 1m`; the phone counts that
  shared connection as a session until it closes. `ssh -O exit phone`
  closes it at once.
- sshd accepts logins only from Tailscale's ranges. Reach the phone by
  its Tailscale name, never a LAN address.
- `ssh phone phone-bridge off` ends every session, yours included, so make
  it the last command. Only when the owner asks.

## adb through Termux, for logs and system state

The phone's own adb (`android-tools`) is paired with itself over Wireless
debugging, which reaches what Termux alone cannot (other apps' logs,
`dumpsys`, settings):

```bash
ssh phone adb devices                       # must list one device
ssh phone 'adb logcat -d -t 500'            # last 500 log lines, no follow
ssh phone 'adb logcat -d -t 500 *:E'        # errors only
ssh phone 'adb shell dumpsys battery'
```

If `adb devices` lists nothing, Wireless debugging is off or its port
changed (it changes each time it is turned on). Unverified: `ssh phone adb
mdns services` should show the new `_adb-tls-connect` port for
`adb connect localhost:<port>`; otherwise ask the owner for the port shown
in Developer options > Wireless debugging. Pairing again needs the owner
at the phone.

## Limits

- Android hides other apps' processes and `/proc/net` from Termux:
  use adb for those.
- The phone is short on storage: do not copy large files or build there.
- `termux-*` commands (toast, notification, clipboard, dialog) work over
  ssh; `termux-config/docs/IDEAS.md` lists uses not built yet.
