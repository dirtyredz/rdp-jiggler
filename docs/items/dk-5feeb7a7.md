---
id: dk-5feeb7a7
type: feature
created: 2026-12-17
status: done
since: 2026-12-17
area:
priority: P1
rank: n
parent:
fixes: []
blocked_by: []
relates: []
---
# Run rdp-jiggler on build-host maintainer session to keep the remote session (Windows App) active without tripping desk-control lease takeover

Goal: Keep the remote desktop session from idling out in Windows App. Must not trip build-host-mcp desk lease takeover detection (desk-control counts non-tagged injected mouse input inside an action window as owner takeover). Deploy under G:\rdp-jiggler-ci\, BelowNormal, startup in maintainer session.

## Notes

### 2026-12-17T19:24:41.503Z · open · agent

Handoff 2026-12-17: build-host jiggler pushed (ad4ac83). Running on build-host maintainer session 2 via schedule rdp-jiggler-build-host-watchdog-b (5 min) + HKCU Run key; deployed to G:\rdp-jiggler-ci\. Not measured: remote session idle signal and first real desk lease pause (plan docs/plans/build-host-jiggler.md). Reopen if owner says the remote session still idles. Old schedule rdp-jiggler-build-host-watchdog stays Disabled (command-deck dk-2d40f7dc). P2 cleanups: dk-e8ec7591.
