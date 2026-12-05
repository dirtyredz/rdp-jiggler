# Architecture
Two PowerShell processes on the home PC: the jiggler loop (`rdp-jiggler.ps1`, pid file) and the tray app (`rdp-jiggler-tray.ps1`) that starts/stops it and keeps `tray-state.json`. Input is sent with `SendInput` into the foreground RDP client only; nothing runs on the remote machine.
