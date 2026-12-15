# Decisions
- 2026-12-05: the tool is its own project/lead (owner ruling). Source lives here; the running install stays at `~/.local-state/tools/rdp-jiggler/` until a deploy script exists.
- 2026-12-05 owner: current behaviour is fine; no changes wanted.
- 2026-12-07 owner: when idle, bring the RDP client forward (AttachThreadInput + SetForegroundWindow, ALT-tap fallback); default on, `-NoActivate` to disable. Supersedes "no changes wanted".
- 2026-12-14 owner: jiggler acts only 07:00-18:00 local time (`-StartHour`/`-EndHour`); outside it the loop idles and resumes at 07:00.
