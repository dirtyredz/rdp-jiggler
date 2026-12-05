' Stops rdp-jiggler.ps1 if it is running (hidden, no console window).
dir = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command ""$f='" & dir & "\rdp-jiggler.pid'; if (Test-Path $f) { Stop-Process -Id (Get-Content $f) -ErrorAction SilentlyContinue; Remove-Item $f }""", 0, False
