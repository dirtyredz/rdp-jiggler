# Architecture
Two PowerShell processes on the home PC: the jiggler loop (`rdp-jiggler.ps1`, pid file) and the tray app (`rdp-jiggler-tray.ps1`) that starts/stops it and keeps `tray-state.json`. Input is sent with `SendInput` into the foreground RDP client only; nothing runs on the remote machine.

build-host instance: `start-build-host.vbs` runs the same loop in maintainer's session (session 3) from `G:\rdp-jiggler-ci\`, BelowNormal, started via HKCU Run `RdpJigglerBuildHost`; it skips every iteration while the desk-control lease is active. Deployed by `scripts/build-host/deploy.ps1`; started/stopped/reported by `scripts/build-host/control.ps1 start|stop|status [-AllDays]` (start = one-shot Interactive task for maintainer, then deleted).
