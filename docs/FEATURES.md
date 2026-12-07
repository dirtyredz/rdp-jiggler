# Features
- Nudges only when an RDP/Citrix/Horizon client is foreground and the owner is idle 60 s.
- Idle (60 s) with a non-RDP window in front: brings the RDP client window forward (restore only if minimized, no move/resize), then nudges. `-NoActivate` disables.
- Tray icon: ON/OFF state, tooltip, uptime, left-click toggle, start with Windows, state remembered.
