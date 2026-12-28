---
id: dk-ea64dd1c
type: bug
created: 2026-12-28
status: done
since: 2026-12-28
area:
priority: P1
rank: w
parent:
fixes: []
blocked_by: []
relates: []
---
# build-host jiggler stayed stopped after 12-19 and weekends are skipped on relaunch


Owner 2026-12-28: Restore the remote desktop keep-alive. Cause: stopped.flag from the 12-19 `control.ps1 stop` (dk-810ff5b5 one-off) was never removed; the planned Monday resume did not happen. The watchdog honoured the flag. Restarted 2026-12-28 10:51 AM CT in session 3 with -AllDays.

Remaining: make every-day behaviour durable (watchdog and HKCU Run both launch start-build-host.vbs without -AllDays). The build-host jiggler runs hidden, no tray icon. The 07:00-18:00 window still applies.

## Owner asks (summarized)
| Words | Slice | Check |
|---|---|---|
| Restore the remote desktop keep-alive | restart in session 3; src/start-build-host.vbs always passes -AllDays | allDays.test.ps1 launcher case; build-host log 2026-12-28 10:54 and 10:56 CT: nudged msrdc, allDays=True |

## Baseline (observed 2026-12-28, build-host)
Before: stopped.flag dated 12-19 5:23 PM present, no jiggler process; launcher passed no -AllDays. After: pid running in session 3, allDays=True, nudging. Weekend operation is covered by allDays.test.ps1 only; no live weekend observation yet.
