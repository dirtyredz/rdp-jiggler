# Plan: run the jiggler on build-host to keep the remote session active (ticket dk-5feeb7a7)

## Owner asks (summarized)
| Date | Words | Slice | Check |
|---|---|---|---|
| 2026-12-17 | Keep the remote desktop session from idling out | `src/rdp-jiggler.ps1` (-LeaseFile/-LowPriority), `src/start-build-host.vbs`, `src/start-build-host.ps1`, `scripts/build-host/deploy.ps1`, Command Deck schedule `rdp-jiggler-build-host-watchdog-b`; no narrowing | Deployment, remote session activity, lease coexistence (see Validation) |

Added constraint (Skippy brief, same day): the synthetic input must not trip the build-host-mcp desk lease takeover detection, and must not disturb the owner's work (no visible clicks/keys into apps).

## Goal / scope
Run the existing jiggler inside maintainer's interactive session on build-host (Windows App = `msrdc`). It pauses completely (no activation, no input) while `G:\desk-control-ci\lease.json` holds a future deadline (or is unreadable). Runs BelowNormal; starts at logon (HKCU Run key) and is kept alive by a 5-min schedule (pidfile prevents doubles). Out of scope: build-host-mcp changes, local PC install, tray. Mode: prototype.

## Validation (post-apply; outcome measurable only on the installed build-host session)
- Deployment: schedule `rdp-jiggler-build-host-watchdog-b` lastRun result 0, jiggler pid in session 2 at BelowNormal, log START shows the lease path. **Observed 2026-12-17 13:05 CT: PASS.**
- Local input send with Windows App in front (accepted by Windows; remote session effect is the pending check below): log `nudged (msrdc in front) sent=1/1/1`. **Observed 13:06:37 CT: PASS.** Baseline: no jiggler process or log existed on build-host before deploy.
- Lease coexistence: lease predicate unit-tested (`scripts/build-host/lease.test.ps1`, 4/4) and `-CheckLease` on build-host's real path returns False with no lease. Reason for no live fake lease: it would write into build-host-mcp's live path. desk-control only counts real/other-software mouse click, wheel, or 3 moves in 250 ms as takeover; one 2 px move plus F15 is below that. **Pending: first real lease with the jiggler running (check the log shows "desk lease active: paused").**
- remote session idle signal itself: not directly measurable from here. **Pending: owner reports whether the remote session still idles out; ticket stays open for that outcome.**
