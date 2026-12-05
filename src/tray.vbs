' Starts the RDP Jiggler tray app hidden. A second copy exits immediately (mutex).
dir = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run "powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & dir & "\rdp-jiggler-tray.ps1""", 0, False
