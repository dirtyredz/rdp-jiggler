# Schedule entry point on build-host: starts the jiggler hidden in maintainer's session. A second copy exits (pidfile check in rdp-jiggler.ps1).
# start-build-host.vbs always runs the jiggler with -AllDays; the -AllDays switch here changes nothing. -DryRun only reports what would happen.
param([switch]$AllDays, [switch]$DryRun)
# stopped.flag is written by scripts\build-host\control.ps1 stop: an explicit stop must not be undone by the 5-min watchdog.
if (Test-Path -LiteralPath "$PSScriptRoot\stopped.flag") { 'skipped: stopped flag'; return }
$a = "`"$PSScriptRoot\start-build-host.vbs`""
if ($AllDays) { $a += ' -AllDays' }
if ($DryRun) { "would launch: wscript $a"; return }
Start-Process -FilePath "$env:SystemRoot\System32\wscript.exe" -ArgumentList $a -WindowStyle Hidden
