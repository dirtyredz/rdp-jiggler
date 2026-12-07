# Plan: bring the RDP window forward when the owner is AFK

## Owner asks (summarized)
| Date | Words | Slice | Check |
|---|---|---|---|
| 2026-12-07 | Bring the remote desktop forward after local inactivity | `src/rdp-jiggler.ps1` activation (commit a951b19), no narrowing | Owner hand test on the installed jiggler (below) |

## Goal / scope
After the idle threshold (60 s), with a non-RDP window in front, activate the RDP client window (restore only if minimized, never move/resize), re-check idle first, then nudge. `-NoActivate` disables. Out of scope: tray, window moving, remote PC changes. Mode: prototype.

## Validation (post-apply; outcome measurable only on the installed app)
Metric: the RDP client becomes the foreground window after idle. Method (installed jiggler, deployed at a951b19, pid restarted): Command Deck in front on one monitor, RDP on another, idle ~90 s; the newest log in `~\.local-state\tools\rdp-jiggler\logs\` shows `activated remote client window` then `nudged`. Baseline: pre-change script (`rdp-jiggler.ps1.pre-activate.bak`) logs nothing and leaves the RDP window behind. Target: activation within one interval (<=90 s) of idle >= 60 s. Pending: owner hand test; the item stays open until it passes.
