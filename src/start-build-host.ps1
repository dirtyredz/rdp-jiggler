# Schedule entry point on build-host: starts the jiggler hidden in maintainer's session. A second copy exits (pidfile check in rdp-jiggler.ps1).
# Optional -AllDays is passed through to the jiggler (weekends too).
param([switch]$AllDays)
$a = "`"$PSScriptRoot\start-build-host.vbs`""
if ($AllDays) { $a += ' -AllDays' }
Start-Process -FilePath "$env:SystemRoot\System32\wscript.exe" -ArgumentList $a -WindowStyle Hidden
