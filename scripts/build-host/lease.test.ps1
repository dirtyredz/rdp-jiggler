<#
.SYNOPSIS
  Tests Test-LeaseActive through rdp-jiggler.ps1 -CheckLease with temp lease files. Exit code = failures.
#>
[CmdletBinding()]
param([switch]$DryRun)
$ErrorActionPreference = 'Stop'
$shell = (Get-Process -Id $PID).Path
$jig = Join-Path $PSScriptRoot '..\..\src\rdp-jiggler.ps1'
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("lease-test-" + [guid]::NewGuid())
New-Item -ItemType Directory $tmp | Out-Null
$fmt = 'yyyy-MM-ddTHH:mm:ss'
$cases = @(
  @('future deadline', ('{{"deadline":"{0}"}}' -f (Get-Date).AddMinutes(10).ToString($fmt)), 'True'),
  @('past deadline', ('{{"deadline":"{0}"}}' -f (Get-Date).AddMinutes(-10).ToString($fmt)), 'False'),
  @('garbage', 'not json {{', 'True'),
  @('missing file', $null, 'False')
)
$failures = 0
try {
  foreach ($c in $cases) {
    $path = Join-Path $tmp ($c[0] -replace ' ', '-')
    if ($null -ne $c[1]) { Set-Content -LiteralPath $path -Value $c[1] }
    $got = (& $shell -NoProfile -ExecutionPolicy Bypass -File $jig -CheckLease $path 2>&1 | Out-String).Trim()
    if ($got -eq $c[2]) { Write-Host "PASS: lease $($c[0]) -> $got" -ForegroundColor Green }
    else { $failures++; Write-Host "FAIL: lease $($c[0]) -> '$got', expected $($c[2])" -ForegroundColor Red }
  }
} finally { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
Write-Host "`nFailures: $failures"
exit $failures
