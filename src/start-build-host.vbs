' build-host-only launcher: starts rdp-jiggler.ps1 hidden, paused while a desk-control lease is active, at low priority.
' Optional argument "-AllDays" is passed through (also act on weekends); default launch is unchanged.
dir = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
extra = ""
If WScript.Arguments.Count > 0 Then
  If LCase(WScript.Arguments(0)) = "-alldays" Then extra = " -AllDays"
End If
CreateObject("WScript.Shell").Run "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\rdp-jiggler.ps1"" -LeaseFile ""G:\desk-control-ci\lease.json"" -LowPriority" & extra, 0, False
