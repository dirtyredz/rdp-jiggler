' Starts rdp-jiggler.ps1 fully hidden (no console window). Safe to run twice; the script refuses a second copy.
dir = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\rdp-jiggler.ps1""", 0, False
