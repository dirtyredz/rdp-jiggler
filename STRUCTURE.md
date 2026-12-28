# STRUCTURE

RDP jiggler: a Windows tray tool that keeps a remote-desktop session from idling out or locking. Runs on the home PC (local PC), not on the remote machine. See `docs/context.md` for the goal and focus constraints.

## Layout
- `src/` — PowerShell/VBS source copied from the live install `~\.local-state\tools\rdp-jiggler\` (the install is NOT replaced yet).
  - `rdp-jiggler.ps1` — the jiggle loop (only 07:00-18:00 local, Mon-Fri unless -AllDays (-StartHour/-EndHour); idle 60 s -> bring RDP client forward unless -NoActivate; RDP client foreground -> 2 px move + F15 tap).
  - `rdp-jiggler-tray.ps1` — tray app: status icon, menu, start-with-Windows, state file. `-Managed` (build-host): no auto-start, Off/Exit write `stopped.flag`, `-LeaseFile/-LowPriority/-AllDays` passed to the jiggler.
  - `tray.vbs`, `start.vbs`, `stop.vbs` — hidden launchers.
  - `start-build-host.vbs` — build-host-only launcher (`-LeaseFile G:\desk-control-ci\lease.json -LowPriority -AllDays`: build-host runs every day, 07:00-18:00): starts the jiggler unless `stopped.flag` exists, and always the managed tray.
  - `start-build-host.ps1` — build-host watchdog entry point (5-min Command Deck schedule): launches `start-build-host.vbs` hidden unless `stopped.flag` exists.
- `scripts/build-host/` — `deploy.ps1` (copy to build-host `G:\rdp-jiggler-ci\` + HKCU Run `RdpJigglerBuildHost`, `-DryRun`), `control.ps1 start|stop|status [-AllDays]` (PID-verified control of the build-host instance, `-DryRun`), `lease.test.ps1`, `allDays.test.ps1`, `stopflag.test.ps1`, `tray.test.ps1`, `startflag.test.ps1`.
- `scripts/owner/` — owner-run steps (`owner-run.ps1` wrapper, example, test), copied from the harness templates.
- `docs/` — context.md (recovered goal), ARCHITECTURE, DECISIONS, FEATURES, ROADMAP, GOTCHAS, `items/` (Docket).

Last full review: none yet.
