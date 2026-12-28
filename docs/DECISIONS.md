# Decisions
- 2026-12-05: the tool is its own project/lead (owner ruling). Source lives here; the running install stays at `~/.local-state/tools/rdp-jiggler/` until a deploy script exists.
- 2026-12-05 owner: current behaviour is fine; no changes wanted.
- 2026-12-07 owner: when idle, bring the RDP client forward (AttachThreadInput + SetForegroundWindow, ALT-tap fallback); default on, `-NoActivate` to disable. Supersedes "no changes wanted".
- 2026-12-14 owner: jiggler acts only 07:00-18:00 local time (`-StartHour`/`-EndHour`); outside it the loop idles and resumes at 07:00.
- 2026-12-19 owner: "we should have full control of that service": `-AllDays` switch (weekends too, default off) and `scripts/build-host/control.ps1`; start launches into maintainer's session via a one-shot Interactive scheduled task (no credentials, no security changes), PID-verified stop only.
- 2026-12-28 owner: the build-host jiggler runs every day however it is launched (dk-ea64dd1c): `start-build-host.vbs` always passes `-AllDays`; the `rdp-jiggler.ps1` default is unchanged.
