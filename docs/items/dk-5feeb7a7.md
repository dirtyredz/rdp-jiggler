---
id: dk-5feeb7a7
type: feature
created: 2026-12-17
status: wip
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
