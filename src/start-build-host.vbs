' build-host-only launcher: starts rdp-jiggler.ps1 hidden (paused while a desk-control lease is active, low priority) unless
' stopped.flag exists, and the tray in managed mode (its mutex refuses a second copy).
' Always passes -AllDays (build-host runs weekends too; the hours window still applies). Arguments are accepted and ignored.
Set fso = CreateObject("Scripting.FileSystemObject")
Set shell = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
ps = "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden "
opts = " -LeaseFile ""G:\desk-control-ci\lease.json"" -LowPriority -AllDays"
If Not fso.FileExists(dir & "\stopped.flag") Then shell.Run ps & "-File """ & dir & "\rdp-jiggler.ps1""" & opts, 0, False
shell.Run ps & "-STA -File """ & dir & "\rdp-jiggler-tray.ps1"" -Managed" & opts, 0, False
