---
id: dk-2ed0ab1f
type: task
created: 2026-12-28
status: todo
since: 2026-12-28
area:
priority: P3
rank: t
parent:
fixes: []
blocked_by: []
relates: []
---
# build-host start can accept a jiggler that is already exiting


Follow-up from sign-off (scoped pass, 2026-12-28): if a jiggler has already taken the flag-exit branch when control.ps1 start probes its pid, start can report a process that is about to exit. The next watchdog tick recovers it because the flag is cleared. Not reproduced live.
