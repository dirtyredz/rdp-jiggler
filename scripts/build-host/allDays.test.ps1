<#
.SYNOPSIS
  Tests -AllDays through rdp-jiggler.ps1 -CheckTime (weekday/Saturday, in/out of hours) and control.ps1 -DryRun. Exit code = failures.
#>
[CmdletBinding()]
param([switch]$DryRun)
$ErrorActionPreference = 'Stop'
$shell = (Get-Process -Id $PID).Path
$jig = Join-Path $PSScriptRoot '..\..\src\rdp-jiggler.ps1'
$ctl = Join-Path $PSScriptRoot 'control.ps1'
$failures = 0
function Check([string]$Name, [string]$Got, [string]$Want) {
  if ($Got -eq $Want) { Write-Host "PASS: $Name -> $Got" -ForegroundColor Green }
  else { $script:failures++; Write-Host "FAIL: $Name -> '$Got', expected $Want" -ForegroundColor Red }
}
# 2026-12-16 is a Wednesday, 2026-12-19 a Saturday.
$cases = @(
  @('weekday in hours', '2026-12-16T10:00:00', $false, 'True'),
  @('weekday out of hours', '2026-12-16T20:00:00', $false, 'False'),
  @('saturday in hours, default', '2026-12-19T10:00:00', $false, 'False'),
  @('saturday in hours, AllDays', '2026-12-19T10:00:00', $true, 'True'),
  @('saturday out of hours, AllDays', '2026-12-19T20:00:00', $true, 'False'),
  @('weekday in hours, AllDays', '2026-12-16T10:00:00', $true, 'True')
)
foreach ($c in $cases) {
  $extra = @(if ($c[2]) { '-AllDays' })
  $got = (& $shell -NoProfile -ExecutionPolicy Bypass -File $jig -CheckTime $c[1] @extra 2>&1 | Out-String).Trim()
  Check $c[0] $got $c[3]
}
foreach ($a in 'status', 'stop', 'start') {
  $out = (& $shell -NoProfile -ExecutionPolicy Bypass -File $ctl $a -DryRun 2>&1 | Out-String)
  Check "control $a -DryRun" ($(if ($LASTEXITCODE -eq 0 -and $out -match 'DRY RUN') { 'ok' } else { "exit $LASTEXITCODE" })) 'ok'
}
$out = (& $shell -NoProfile -ExecutionPolicy Bypass -File $ctl start -AllDays -DryRun 2>&1 | Out-String)
Check 'control start -AllDays -DryRun' ($(if ($LASTEXITCODE -eq 0 -and $out -match 'start-build-host\.vbs"\s+-AllDays') { 'ok' } else { "exit $LASTEXITCODE" })) 'ok'
# start-build-host.vbs (every build-host launch path) must pass -AllDays on its own: run a copy beside a stub jiggler.
$tmp = Join-Path $env:TEMP "allDays-vbs-$PID"
New-Item -ItemType Directory -Force $tmp | Out-Null
try {
  Copy-Item (Join-Path $PSScriptRoot '..\..\src\start-build-host.vbs') $tmp
  Set-Content (Join-Path $tmp 'rdp-jiggler.ps1') 'param($LeaseFile, [switch]$LowPriority, [switch]$AllDays) "$AllDays" | Set-Content "$PSScriptRoot\got.txt"'
  $got = Join-Path $tmp 'got.txt'
  foreach ($arg in @(@(), @('-AllDays'))) {
    Remove-Item $got -ErrorAction SilentlyContinue
    & "$env:SystemRoot\System32\cscript.exe" //B //Nologo (Join-Path $tmp 'start-build-host.vbs') @arg
    for ($i = 0; $i -lt 100 -and -not ((Test-Path $got) -and (Get-Content $got)); $i++) { Start-Sleep -Milliseconds 200 }
    Check "start-build-host.vbs '$arg' -> AllDays" ([string](Get-Content $got -ErrorAction SilentlyContinue)) 'True'
  }
} finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
Write-Host "`nFailures: $failures"
exit $failures
