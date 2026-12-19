<#
.SYNOPSIS
  Tests that src\start-build-host.ps1 (the watchdog entry point) skips launching while stopped.flag exists, and launches (dry run) once it is gone.
  Runs against a temp copy, never touches build-host. Exit code = failures.
#>
[CmdletBinding()]
param([switch]$DryRun)
$ErrorActionPreference = 'Stop'
$shell = (Get-Process -Id $PID).Path
$src = Join-Path $PSScriptRoot '..\..\src\start-build-host.ps1'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("stopflag-test-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$failures = 0
function Check([string]$Name, [string]$Got, [string]$Want) {
  if ($Got -like $Want) { Write-Host "PASS: $Name -> $Got" -ForegroundColor Green }
  else { $script:failures++; Write-Host "FAIL: $Name -> '$Got', expected $Want" -ForegroundColor Red }
}
function Invoke-Entry { (& $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $tmp 'start-build-host.ps1') -DryRun 2>&1 | Out-String).Trim() }
try {
  Copy-Item -LiteralPath $src -Destination $tmp
  Check 'no flag -> would launch' (Invoke-Entry) 'would launch:*start-build-host.vbs*'
  Set-Content -LiteralPath (Join-Path $tmp 'stopped.flag') -Value 'x'
  Check 'flag present -> skipped' (Invoke-Entry) 'skipped: stopped flag'
  Remove-Item -LiteralPath (Join-Path $tmp 'stopped.flag')
  Check 'flag removed -> would launch' (Invoke-Entry) 'would launch:*'
  $ctl = Join-Path $PSScriptRoot 'control.ps1'
  $dry = (& $shell -NoProfile -ExecutionPolicy Bypass -File $ctl stop -DryRun 2>&1 | Out-String)
  Check 'control stop dry run: flag first + re-check' ($dry -replace '\s+', ' ') '*would FIRST create*stopped.flag*re-check*replacement*'
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "`nFailures: $failures"
exit $failures
