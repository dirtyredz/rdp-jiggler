# Schedule entry point on build-host: starts the jiggler hidden in maintainer's session. A second copy exits (pidfile check in rdp-jiggler.ps1).
Start-Process -FilePath "$env:SystemRoot\System32\wscript.exe" -ArgumentList "`"$PSScriptRoot\start-build-host.vbs`"" -WindowStyle Hidden
