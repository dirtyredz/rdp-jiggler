<#
.SYNOPSIS
  Keeps a remote desktop session from idling out or locking while its window is in front.

.DESCRIPTION
  Runs on the HOME PC. Every 30-90 s (random) it checks:
    1. Is the foreground window a remote-desktop client (RDP, Windows App, Citrix, Horizon)?
    2. Have you been idle locally for at least -IdleSeconds?
  If both, it nudges the mouse 1 px and back. The remote client forwards that as normal input,
  so the remote PC sees activity. It never moves the mouse while you are actively using it, and does
  nothing when the PC is locked. When another window is in front and you have been idle for
  -IdleSeconds, it first brings the remote client window to the front (restoring it only if
  minimized; never moving or resizing it), then nudges. Use -NoActivate to disable that.
  It acts only during the active window (local time, Mon-Fri, default 07:00 to 18:00); outside it the loop keeps
  running but does nothing, and resumes by itself when the window opens.
  It exits without sending input once a stopped.flag file (written by the build-host Off/stop paths) is beside the script.

.PARAMETER IdleSeconds
  Only nudge after this many seconds without real input. Default 60.

.PARAMETER MinInterval
  Minimum seconds between checks. Default 30.

.PARAMETER MaxInterval
  Maximum seconds between checks. Default 90. Choose a value below the session idle timeout.

.PARAMETER Processes
  Remote client process names to treat as "remote desktop in view".
  Default: mstsc (Remote Desktop), msrdc (Windows App / AVD), CDViewer + wfica32 (Citrix), vmware-view (Horizon).

.PARAMETER DryRun
  Log what it would do without moving the mouse or switching windows.

.PARAMETER NoActivate
  Do not bring the remote client window forward when you are idle and another window is in front.

.PARAMETER StartHour
  Local hour (0-23) the jiggler starts acting. Default 7 (07:00).

.PARAMETER EndHour
  Local hour (0-24) the jiggler stops acting; active while StartHour <= time < EndHour. Default 18 (18:00).

.PARAMETER LeaseFile
  Path of a desk-control lease file (JSON with a local ISO `deadline`). While the file exists and its deadline is in the future,
  the loop does nothing (no activation, no input); an unreadable or unparseable file counts as active. Default empty = no lease check.

.PARAMETER LowPriority
  Run this process at BelowNormal priority.

.PARAMETER AllDays
  Also act on Saturday and Sunday (the hours window is unchanged). Default off = Mon-Fri only.

.PARAMETER CheckLease
  Test hook: print True/False for whether this lease file is active, then exit without running.

.PARAMETER CheckTime
  Test hook: print True/False for whether this time is inside the active window, then exit without running.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ~\.local-state\tools\rdp-jiggler\rdp-jiggler.ps1

.NOTES
  Stop it: Stop-Process -Id (Get-Content ~\.local-state\tools\rdp-jiggler\rdp-jiggler.pid)
  Logs: ~\.local-state\tools\rdp-jiggler\logs\
  Exit codes: 0 = stopped normally, 1 = error.
#>
param(
  [int]$IdleSeconds = 60,
  [int]$MinInterval = 30,
  [int]$MaxInterval = 90,
  [string[]]$Processes = @('mstsc', 'msrdc', 'CDViewer', 'wfica32', 'vmware-view'),
  [switch]$DryRun,
  [switch]$NoActivate,
  [int]$StartHour = 7,
  [int]$EndHour = 18,
  [Nullable[datetime]]$CheckTime,
  [string]$LeaseFile = '',
  [switch]$LowPriority,
  [switch]$AllDays,
  [string]$CheckLease = ''
)

function Test-ActiveHours([datetime]$Now, [int]$Start = 7, [int]$End = 18, [bool]$Weekends = $false) {
  ($Weekends -or $Now.DayOfWeek -notin 'Saturday','Sunday') -and $Now.Hour -ge $Start -and $Now.Hour -lt $End
}
# Fail safe: a lease file that exists but cannot be read or has no valid deadline counts as active.
function Test-LeaseActive([string]$Path) {
  if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return $false }
  try { return ([datetime](Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json).deadline) -gt (Get-Date) } catch { return $true }
}
if ($CheckLease) { Test-LeaseActive $CheckLease; exit 0 }
if ($null -ne $CheckTime) { Test-ActiveHours ([datetime]$CheckTime) $StartHour $EndHour $AllDays.IsPresent; exit 0 }

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$pidFile = Join-Path $root 'rdp-jiggler.pid'
# Already running: exit silently before creating a log or rotating (a watchdog launches this every few minutes).
if (Test-Path $pidFile) {
  $old = Get-Process -Id ([int](Get-Content $pidFile)) -ErrorAction SilentlyContinue
  if ($old -and $old.ProcessName -like 'powershell*') { exit 0 }
}

$logDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$log = Join-Path $logDir ("rdp-jiggler-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
function Write-Log($msg) { "{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg | Add-Content -Path $log }

# Keep only the 20 newest logs.
Get-ChildItem $logDir -Filter 'rdp-jiggler-*.log' | Sort-Object LastWriteTime -Descending |
  Select-Object -Skip 20 | Remove-Item -Force -ErrorAction SilentlyContinue

Add-Type @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
public static class Jig {
  [StructLayout(LayoutKind.Sequential)] struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
  [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public MOUSEINPUT mi; } // must be 40 bytes on x64
  [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LASTINPUTINFO i);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", SetLastError=true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);
  public static uint IdleMs() {
    var i = new LASTINPUTINFO(); i.cbSize = (uint)Marshal.SizeOf(i);
    GetLastInputInfo(ref i); return (uint)Environment.TickCount - i.dwTime;
  }
  static uint Move(int dx, int dy) {
    var inp = new INPUT[1]; inp[0].type = 0; inp[0].mi.dx = dx; inp[0].mi.dy = dy; inp[0].mi.dwFlags = 0x0001; // MOUSEEVENTF_MOVE
    return SendInput(1, inp, Marshal.SizeOf(typeof(INPUT)));
  }
  [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort vk, scan; public uint dwFlags, time; public IntPtr extra; public long pad; }
  [StructLayout(LayoutKind.Sequential)] struct KINPUT { public uint type; public KEYBDINPUT ki; }
  [DllImport("user32.dll", EntryPoint="SendInput")] static extern uint SendKey(uint n, KINPUT[] inputs, int size);
  static uint Key(uint flags) {
    var k = new KINPUT[1]; k[0].type = 1; k[0].ki.vk = 0x7E; k[0].ki.scan = 0x66; k[0].ki.dwFlags = flags; // VK_F15
    return SendKey(1, k, Marshal.SizeOf(typeof(KINPUT)));
  }
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool AttachThreadInput(uint from, uint to, bool attach);
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  // First visible, titled top-level window owned by one of the named processes (EnumWindows is top-of-z-order first,
  // so with several clients the most recently used one wins). Zero if none.
  public static IntPtr FindClient(string[] names) {
    IntPtr found = IntPtr.Zero;
    EnumWindows(delegate(IntPtr h, IntPtr l) {
      if (!IsWindowVisible(h) || GetWindowTextLength(h) == 0) return true;
      uint pid; GetWindowThreadProcessId(h, out pid);
      try {
        string n = Process.GetProcessById((int)pid).ProcessName;
        foreach (string x in names) if (string.Equals(x, n, StringComparison.OrdinalIgnoreCase)) { found = h; return false; }
      } catch { }
      return true;
    }, IntPtr.Zero);
    return found;
  }
  // Restore only if minimized, then foreground it: attach to the current foreground thread's input queue to get past
  // the foreground lock; fall back to an ALT tap (which Windows treats as the input that unlocks it).
  public static bool Activate(IntPtr target) {
    if (IsIconic(target)) ShowWindow(target, 9); // SW_RESTORE
    uint pid; uint fgThread = GetWindowThreadProcessId(GetForegroundWindow(), out pid), me = GetCurrentThreadId();
    bool attached = fgThread != 0 && fgThread != me && AttachThreadInput(me, fgThread, true);
    SetForegroundWindow(target);
    if (attached) AttachThreadInput(me, fgThread, false);
    if (GetForegroundWindow() == target) return true;
    keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, 2, UIntPtr.Zero); // VK_MENU down/up
    SetForegroundWindow(target);
    return GetForegroundWindow() == target;
  }
  public static int Sizes() { return Marshal.SizeOf(typeof(INPUT)) * 100 + Marshal.SizeOf(typeof(KINPUT)); }
  static int dir = 1;
  // One-way move per nudge (alternating) so the remote client can't merge it into "no movement",
  // plus an F15 tap (no physical key, no app binds it) which every remote client forwards as activity.
  // Returns "mouse/keydown/keyup" sent counts (1/1/1 = OK, 0 = Windows rejected it).
  public static string Nudge() {
    uint m = Move(dir * 2, 0); dir = -dir;
    uint d = Key(0); System.Threading.Thread.Sleep(30); uint u = Key(2); // KEYEVENTF_KEYUP
    return m + "/" + d + "/" + u;
  }
}
'@

$PID | Set-Content $pidFile
if ($LowPriority) { (Get-Process -Id $PID).PriorityClass = 'BelowNormal' }
Write-Log "START pid=$PID idle=${IdleSeconds}s interval=${MinInterval}-${MaxInterval}s dryRun=$DryRun allDays=$AllDays lease='$LeaseFile' activate=$(-not $NoActivate) clients=$($Processes -join ',')"
$nudges = 0
$dayText = if ($AllDays) { 'every day' } else { 'Mon-Fri' }
$wasActive = $null
$wasLeased = $false
try {
  while ($true) {
    Start-Sleep -Seconds (Get-Random -Minimum $MinInterval -Maximum ($MaxInterval + 1))
    # A copy the watchdog was starting while Off/Exit/stop ran publishes its pid too late to be killed: it leaves here.
    if (Test-Path -LiteralPath (Join-Path $root 'stopped.flag')) { Write-Log 'stopped.flag present: exiting'; break }
    $active = Test-ActiveHours (Get-Date) $StartHour $EndHour $AllDays.IsPresent
    if ($active -ne $wasActive) {
      Write-Log $(if ($active) { "entering active hours ($dayText ${StartHour}:00-${EndHour}:00)" } else { "outside active hours ($dayText ${StartHour}:00-${EndHour}:00$(if (-not $AllDays) { ', off weekends' })): paused" })
      $wasActive = $active
    }
    if (-not $active) { continue }
    $leased = Test-LeaseActive $LeaseFile
    if ($leased -ne $wasLeased) { Write-Log $(if ($leased) { 'desk lease active: paused' } else { 'desk lease ended: resumed' }); $wasLeased = $leased }
    if ($leased) { continue }
    $h = [Jig]::GetForegroundWindow()
    if ($h -eq [IntPtr]::Zero) { continue }   # locked / no foreground window
    $fgPid = 0; [void][Jig]::GetWindowThreadProcessId($h, [ref]$fgPid)
    $name = (Get-Process -Id $fgPid -ErrorAction SilentlyContinue).ProcessName
    $activated = $false
    if ($Processes -notcontains $name) {
      if ($NoActivate -or [Jig]::IdleMs() -lt ($IdleSeconds * 1000)) { continue }
      $target = [Jig]::FindClient($Processes)
      if ($target -eq [IntPtr]::Zero) { Write-Log "idle, but no remote client window found"; continue }
      if ($DryRun) { Write-Log "would activate remote client window (foreground was $name)"; continue }
      if ([Jig]::IdleMs() -lt ($IdleSeconds * 1000)) { continue }   # you came back; leave it alone
      $was = $name
      if (-not [Jig]::Activate($target)) { Write-Log "activate FAILED (foreground was $was)"; continue }
      $activated = $true
      $h = [Jig]::GetForegroundWindow(); $fgPid = 0; [void][Jig]::GetWindowThreadProcessId($h, [ref]$fgPid)
      $name = (Get-Process -Id $fgPid -ErrorAction SilentlyContinue).ProcessName
      Write-Log "activated remote client window ($name; foreground was $was)"
    }
    # Activation itself counts as input, so it skips the idle re-check; otherwise you're using it: leave it alone.
    if (-not $activated -and [Jig]::IdleMs() -lt ($IdleSeconds * 1000)) { continue }
    if ($DryRun) { Write-Log "would nudge ($name in front)"; continue }
    $sent = [Jig]::Nudge(); $nudges++
    Write-Log "nudged ($name in front) sent=$sent total=$nudges"
  }
} catch {
  Write-Log "FAILED: $($_.Exception.Message)"
  Write-Log "FAILED exit=1 log=$log"
  exit 1
} finally {
  Remove-Item (Join-Path $root 'rdp-jiggler.pid') -ErrorAction SilentlyContinue
}
