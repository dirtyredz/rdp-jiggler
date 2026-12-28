---
id: dk-f9fb03aa
type: feature
created: 2026-12-28
status: done
since: 2026-12-28
area:
priority: P1
rank: y
parent:
fixes: []
blocked_by: []
relates: []
---
# Show the jiggler tray icon on build-host


Owner 2026-12-28: "RDP jiggler on build-host why does it not have a tray icon like local PC has?" Show the tray icon in the owner build-host session 3; Off/Exit respect stopped.flag; lease pause and every day kept. Switch build-host over after 6 PM CT 2026-12-28.

## Owner asks (summarized)
| Words | Slice | Check |
|---|---|---|
| "RDP jiggler on build-host why does it not have a tray icon like local PC has?" | managed mode in src/rdp-jiggler-tray.ps1; start-build-host.vbs launches it; deploy.ps1 copies it | build-host control.ps1 status TRAY=running session=3; icon visible: owner confirmation pending |
| (Skippy) Off/Exit respect the stop flag; lease pause and every day kept | tray Stop/On paths, -LeaseFile/-LowPriority/-AllDays passthrough | tray.test.ps1 |

## Baseline (observed 2026-12-28, build-host)
Before: tray script not deployed, no tray process, no icon. After (11:03 CT): tray pid 18972 and jiggler pid 6832 in session 3. Durable stop (validator, 11:04-11:13 CT): stopped.flag absent and running before; after stop, stopped across watchdog ticks 11:06 and 11:11; restarted.

## Live check of the late-launch guard (2026-12-28 11:22 CT, build-host, deployed 7d1483e)
After control.ps1 stop (flag set, the same flag tray Off/Exit writes), a late jiggler (pid 21744, build-host args, launched over ssh) logged "stopped.flag present: exiting" after 42 s, exit 0, no nudge or activation lines, no pidfile left. control.ps1 start then ran pid 2928 in session 3 with tray pid 18972. The tray menu itself was not clicked, and the start-while-late-copy case is covered by startflag.test.ps1 only.

## Notes

### 2026-12-28T17:30:25.988Z · open · owner

2026-12-28 11:30 CT: owner confirmed in Needs You: 'Yes, I see it (On)' - tray icon visible on build-host session 3.
