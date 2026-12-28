# Features
- Nudges only when an RDP/Citrix/Horizon client is foreground and the owner is idle 60 s.
- Idle (60 s) with a non-RDP window in front: brings the RDP client window forward (restore only if minimized, no move/resize), then nudges. `-NoActivate` disables.
- Tray icon: ON/OFF state, tooltip, uptime, left-click toggle, start with Windows, state remembered. build-host runs it in managed mode: Off/Exit stick against the watchdog (`stopped.flag`), no start-with-Windows item.
- Active hours: acts only 07:00-18:00 local (`-StartHour 7 -EndHour 18`); outside, the loop keeps running idle and resumes at 07:00. Each transition is logged once.
- `-AllDays`: also acts Sat/Sun (hours window unchanged); default off, except the build-host launcher always passes it. build-host control: `scripts/build-host/control.ps1 start|stop|status [-AllDays] [-DryRun]`.
