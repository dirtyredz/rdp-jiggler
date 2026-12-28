# Gotchas
- Windows sends simulated input only to the foreground window. The jiggler only acts once the owner has been idle (60 s): it then brings the RDP client forward (re-checking idle first) and nudges. While the owner is active it does nothing, so the remote session may still time out.
- Tray and menu visuals were never verified by an agent (no screen access).
- Active window is 07:00-18:00 local; weekends are paused by default, `-AllDays` lifts the weekend pause (the hours window still applies). The build-host launcher `start-build-host.vbs` always passes `-AllDays`, so build-host runs every day. The tray still shows ON while paused (outside the window or on weekends); the log records the pause.
- build-host: the jiggler pauses while a desk-control lease file (`-LeaseFile`) has a future deadline (unreadable file = paused), because desk-control counts non-tagged injected mouse input in an action window (3 moves/250 ms, or a click/wheel) as owner takeover.
