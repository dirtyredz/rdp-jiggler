' build-host-only launcher: starts rdp-jiggler.ps1 hidden, paused while a desk-control lease is active, at low priority.
dir = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\rdp-jiggler.ps1"" -LeaseFile ""G:\desk-control-ci\lease.json"" -LowPriority", 0, False
