<#
.SYNOPSIS
  Starts, stops or reports the build-host jiggler instance (G:\rdp-jiggler-ci\) so nobody needs ad-hoc taskkill.

.DESCRIPTION
  Works from any directory. scp's a small helper to host 'build-host' and runs it over ssh; logs under <repo>\.tmp\owner-runs\.
  The instance is identified by G:\rdp-jiggler-ci\rdp-jiggler.pid and verified before any action: the PID must be alive
  AND be a powershell process whose command line runs rdp-jiggler.ps1 (CIM). Nothing else is ever stopped.
    status  Tray running (PID, session), jiggler PID, session, priority, whether -AllDays is set, last 8 lines of the newest log. Prints STATE=running|stopped.
    stop    Creates G:\rdp-jiggler-ci\stopped.flag FIRST (the 5-min watchdog start-build-host.ps1 then skips), stops exactly the
            verified PID, re-checks ~10 s and stops any replacement a racing watchdog launched, removes a stale pidfile,
            and fails if an instance remains.
    start   Removes stopped.flag, then no-op when already running. Otherwise registers a one-shot scheduled task for maintainer (Interactive logon, so it
            runs in his logged-on desktop session, not session 0 / the ssh session), runs start-build-host.vbs through it
            (which always passes -AllDays and also opens the tray), deletes the task, then confirms PID, session and log. No credentials or security
            settings are touched. Fails if maintainer has no interactive session or the process lands in session 0.
  Touches only G:\rdp-jiggler-ci\ and its own one-shot task on build-host. Run scripts\build-host\deploy.ps1 first if files changed.
  Exit codes: 0 done (or dry run), 1 prerequisite missing, 2 step failed.

.PARAMETER Action
  status | stop | start.

.PARAMETER AllDays
  start only: accepted for compatibility; start-build-host.vbs always launches with -AllDays (weekends too).

.PARAMETER DryRun
  Change nothing; print and log what would happen.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory, Position = 0)][ValidateSet('start', 'stop', 'status')][string]$Action,
  [switch]$AllDays,
  [switch]$DryRun
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\owner\owner-run.ps1')
Initialize-OwnerRun "build-host-control-$Action"
$allText = if ($AllDays) { ' -AllDays' } else { '' }
Write-Log ("build-host jiggler {0}{1} ({2}). Repo: $script:RepoRoot" -f $Action, $allText, $(if ($DryRun) { 'dry run' } else { 'execute' }))
if ($AllDays -and $Action -ne 'start') { Complete-OwnerRun 1 '-AllDays only applies to start.' }

$remoteDir = 'G:\rdp-jiggler-ci'
$launchArg = '"' + "$remoteDir\start-build-host.vbs" + '"' + $allText   # one launch spec: dry-run preview and the real task action
$helper = Join-Path $script:RepoRoot '.tmp\build-host-control-remote.ps1'
$helperText = @'
param([string]$Action, [switch]$AllDays)
$ErrorActionPreference = 'Stop'
$dir = 'G:\rdp-jiggler-ci'
$pidFile = Join-Path $dir 'rdp-jiggler.pid'
$flagFile = Join-Path $dir 'stopped.flag'

# The verified instance: pid from the pidfile, alive, powershell, command line runs rdp-jiggler.ps1. Else $null.
function Get-Instance {
  if (-not (Test-Path -LiteralPath $pidFile)) { return $null }
  $raw = (Get-Content -LiteralPath $pidFile -Raw).Trim()
  if ($raw -notmatch '^\d+$') { return $null }
  $c = Get-CimInstance Win32_Process -Filter "ProcessId=$raw" -ErrorAction SilentlyContinue
  if ($c -and $c.Name -like 'powershell*' -and $c.CommandLine -match 'rdp-jiggler\.ps1') { return $c }
  return $null
}
function Show-Status {
  $tray = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'powershell%'" | Where-Object { $_.CommandLine -match 'rdp-jiggler-ci\\rdp-jiggler-tray\.ps1' })
  if ($tray) { $tray | ForEach-Object { "TRAY=running pid=$($_.ProcessId) session=$($_.SessionId)" } } else { 'TRAY=not running' }
  $c = Get-Instance
  'STOPPED-BY-CONTROL=' + $(if (Test-Path -LiteralPath $flagFile) { 'yes' } else { 'no' })
  if (-not $c) {
    'STATE=stopped'
    if (Test-Path -LiteralPath $pidFile) { 'pidfile present but stale (' + (Get-Content -LiteralPath $pidFile -Raw).Trim() + ')' } else { 'no pidfile' }
  } else {
    $p = Get-Process -Id $c.ProcessId
    'STATE=running'
    "pid=$($c.ProcessId) session=$($c.SessionId) priority=$($p.PriorityClass) allDays=$($c.CommandLine -match '-AllDays') started=$($p.StartTime)"
  }
  $log = Get-ChildItem (Join-Path $dir 'logs') -Filter 'rdp-jiggler-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($log) { "log: $($log.FullName)"; Get-Content -LiteralPath $log.FullName -Tail 8 } else { 'no logs' }
}

switch ($Action) {
  'status' { Show-Status }
  'stop' {
    # Flag FIRST so a watchdog that has not yet checked it cannot relaunch; then stop; then sweep for a replacement
    # launched by a watchdog run that passed its flag check just before the flag existed.
    Set-Content -LiteralPath $flagFile -Value (Get-Date -Format o)
    $stopped = @()
    $deadline = (Get-Date).AddSeconds(10)
    $c = Get-Instance
    while ($true) {
      if ($c) {
        Stop-Process -Id $c.ProcessId -Force
        for ($i = 0; $i -lt 20 -and (Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
        if (Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue) { throw "pid $($c.ProcessId) did not exit" }
        $stopped += $c.ProcessId
      }
      if ((Get-Date) -ge $deadline) { break }
      Start-Sleep -Seconds 1
      $c = Get-Instance
    }
    if (Get-Instance) { throw 'a jiggler instance is still running after stop' }
    if (Test-Path -LiteralPath $pidFile) { Remove-Item -LiteralPath $pidFile -Force; 'removed stale pidfile' }
    if (-not $stopped) { 'not running; stopped.flag set'; return }
    'stopped pid ' + $stopped[0] + $(if ($stopped.Count -gt 1) { ' and replacement pid ' + ($stopped[1..($stopped.Count - 1)] -join ', ') } else { '' }) + '; stopped.flag set'
  }
  'start' {
    # Flag goes even when an instance is live: a late flagged copy would otherwise exit and the watchdog keep skipping.
    Remove-Item -LiteralPath $flagFile -Force -ErrorAction SilentlyContinue
    if (Get-Instance) { 'already running (no-op)'; Show-Status; return }
    if (Test-Path -LiteralPath $pidFile) { Remove-Item -LiteralPath $pidFile -Force; 'removed stale pidfile' }
    $user = (whoami).Trim()
    $sess = (query user 2>$null | Select-String -SimpleMatch (($user -split '\\')[-1]) | Select-Object -First 1)
    if (-not $sess -or "$sess" -notmatch '\sActive\s') { throw "no Active interactive session for $user (query user); the jiggler needs the desktop" }
    $arg = '__LAUNCH_ARG__'
    $name = 'RdpJigglerBuildHostOneShot'
    $t = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\wscript.exe" -Argument $arg
    $p = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive
    try {
      Register-ScheduledTask -TaskName $name -Action $t -Principal $p -Force | Out-Null
      Start-ScheduledTask -TaskName $name
      for ($i = 0; $i -lt 30 -and -not (Get-Instance); $i++) { Start-Sleep -Seconds 1 }
    } finally {
      Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
    }
    $c = Get-Instance
    if (-not $c) { throw 'jiggler did not appear (no verified pidfile within 30 s)' }
    if ($c.SessionId -eq 0) { throw "jiggler landed in session 0 (pid $($c.ProcessId)); it needs the interactive desktop" }
    Show-Status
  }
}
'@

if ($DryRun) {
  Write-Log "DRY RUN: scp helper -> build-host:G:/rdp-jiggler-ci/build-host-control-remote.ps1 ; ssh build-host powershell -File it -Action $Action$allText"
  switch ($Action) {
    'status' { Write-Log "DRY RUN: would read $remoteDir\rdp-jiggler.pid, verify the pid is powershell running rdp-jiggler.ps1 (CIM), show session/priority/-AllDays, STOPPED-BY-CONTROL yes/no (stopped.flag) and the last 8 lines of the newest log." }
    'stop'   { Write-Log "DRY RUN: would FIRST create $remoteDir\stopped.flag so the watchdog does not relaunch, then stop only the verified pid from $remoteDir\rdp-jiggler.pid, re-check for ~10 s and stop any replacement instance, remove a stale pidfile, and fail if one is still running. Nothing else is touched." }
    'start'  { Write-Log "DRY RUN: would delete $remoteDir\stopped.flag, no-op if running; else register one-shot task RdpJigglerBuildHostOneShot (maintainer, Interactive) running wscript $launchArg, delete it, confirm pid in a non-zero session plus log tail." }
  }
  Complete-OwnerRun 0
}

$scp = Find-Tool 'scp'; $ssh = Find-Tool 'ssh'
if (-not $scp -or -not $ssh) { Complete-OwnerRun 1 'scp/ssh not found on PATH.' }
New-Item -ItemType Directory -Force (Split-Path $helper) | Out-Null
Set-Content -LiteralPath $helper -Value $helperText.Replace('__LAUNCH_ARG__', $launchArg) -Encoding UTF8
$code = Invoke-Native $scp @($helper, "build-host:$($remoteDir.Replace('\','/'))/")
if ($code -ne 0) { Complete-OwnerRun 2 "scp helper failed (exit $code)." }
$code = Invoke-Native $ssh @('build-host', "powershell -NoProfile -ExecutionPolicy Bypass -File $remoteDir\build-host-control-remote.ps1 -Action $Action$allText")
if ($code -ne 0) { Complete-OwnerRun 2 "remote $Action failed (exit $code)." }
Complete-OwnerRun 0
