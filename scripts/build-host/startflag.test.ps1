<#
.SYNOPSIS
  Tests that control.ps1's remote `start` clears stopped.flag even when a jiggler pid is already live (a late flagged copy
  would otherwise exit and the watchdog keep skipping). Runs the helper text against a temp dir with stubbed process and
  task cmdlets; never touches build-host, real tasks or processes. Exit code = failures.
#>
[CmdletBinding()]
param([switch]$DryRun)
$ErrorActionPreference = 'Stop'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("startflag-test-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$failures = 0
function Check([string]$Name, [string]$Got, [string]$Want) {
  if ($Got -like $Want) { Write-Host "PASS: $Name -> $Got" -ForegroundColor Green }
  else { $script:failures++; Write-Host "FAIL: $Name -> '$Got', expected $Want" -ForegroundColor Red }
}
try {
  $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'control.ps1'), [ref]$null, [ref]$null)
  $assign = $ast.Find({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and $x.Left.Extent.Text -eq '$helperText' }, $true)
  $text = $assign.Right.Expression.Value
  if (-not $text.Contains("'G:\rdp-jiggler-ci'")) { throw 'helper no longer sets its dir literally; update this test' }
  $helper = [scriptblock]::Create($text.Replace("'G:\rdp-jiggler-ci'", "'$tmp'"))

  function Get-CimInstance { param($ClassName, $Filter, $ErrorAction)
    if ($Filter -eq 'ProcessId=4242') { [pscustomobject]@{ Name = 'powershell.exe'; ProcessId = 4242; SessionId = 3; CommandLine = 'powershell -File rdp-jiggler.ps1' } } }
  function Get-Process { param($Id, $ErrorAction) [pscustomobject]@{ PriorityClass = 'BelowNormal'; StartTime = 'then' } }
  foreach ($n in 'Register-ScheduledTask', 'Start-ScheduledTask', 'Unregister-ScheduledTask', 'New-ScheduledTaskAction', 'New-ScheduledTaskPrincipal') {
    Set-Item "function:$n" { throw 'start must not touch tasks while an instance is running' }
  }
  Set-Content (Join-Path $tmp 'rdp-jiggler.pid') '4242'
  Set-Content (Join-Path $tmp 'stopped.flag') 'x'
  $out = (& $helper -Action start | Out-String)
  Check 'running instance: reports no-op' ($out -replace '\s+', ' ') '*already running (no-op)*STOPPED-BY-CONTROL=no*pid=4242*'
  Check 'running instance: stopped.flag cleared' "$(Test-Path (Join-Path $tmp 'stopped.flag'))" 'False'
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "`nFailures: $failures"
exit $failures
