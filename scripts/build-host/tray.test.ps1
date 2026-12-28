<#
.SYNOPSIS
  Tests the build-host tray wiring without UI: the tray's jiggler start/stop/flag functions (taken from the script's AST, with
  Start-Process stubbed) and start-build-host.vbs with and without stopped.flag (stub jiggler and tray). Exit code = failures.
#>
[CmdletBinding()]
param([switch]$DryRun)
$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot '..\..\src'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("tray-test-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$failures = 0
function Check([string]$Name, [string]$Got, [string]$Want) {
  if ($Got -like $Want) { Write-Host "PASS: $Name -> $Got" -ForegroundColor Green }
  else { $script:failures++; Write-Host "FAIL: $Name -> '$Got', expected $Want" -ForegroundColor Red }
}
try {
  $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $src 'rdp-jiggler-tray.ps1'), [ref]$null, [ref]$null)
  foreach ($n in 'Get-JigProc', 'Start-Jig', 'Stop-Jig', 'Restore-State') {
    $f = $ast.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $n }, $true)
    . ([scriptblock]::Create($f.Extent.Text))
  }
  $script:launched = @()
  function Start-Process { param($FilePath, $WindowStyle, $ArgumentList) $script:launched += ($ArgumentList -join ' ') }
  $root = $tmp
  $pidFile = Join-Path $tmp 'rdp-jiggler.pid'; $stateFile = Join-Path $tmp 'tray-state.json'; $flagFile = Join-Path $tmp 'stopped.flag'

  $Managed = $true; $LeaseFile = 'G:\a b\lease.json'; $LowPriority = $true; $AllDays = $true
  Restore-State
  Check 'managed: tray launch starts nothing' "$($script:launched.Count)" '0'
  Stop-Jig
  Check 'managed: off writes stopped.flag' "$(Test-Path $flagFile)" 'True'
  Start-Jig
  Check 'managed: on removes stopped.flag' "$(Test-Path $flagFile)" 'False'
  Check 'managed: on passes build-host args' $script:launched[-1] '*rdp-jiggler.ps1" -LeaseFile "G:\a b\lease.json" -LowPriority -AllDays'

  $Managed = $false; $LeaseFile = ''; $LowPriority = $false; $AllDays = $false; $script:launched = @()
  Stop-Jig
  Check 'unmanaged: off writes no flag' "$(Test-Path $flagFile)" 'False'
  Set-Content $flagFile 'x'
  function Start-Sleep { }
  Restore-State
  Remove-Item function:Start-Sleep
  Check 'unmanaged: tray launch starts plain jiggler' $script:launched[-1] '*-File "*rdp-jiggler.ps1"'
  Check 'unmanaged: flag left alone' "$(Test-Path $flagFile)" 'True'
  Remove-Item function:Start-Process

  # Race: managed Off finds no pid, then a jiggler the watchdog was already starting publishes one. It must not survive.
  # The real jiggler runs from the temp copy with -DryRun, so it never sends input or touches a window.
  $Managed = $true
  Remove-Item $pidFile, $flagFile -ErrorAction SilentlyContinue
  Copy-Item (Join-Path $src 'rdp-jiggler.ps1') $tmp
  Stop-Jig
  $late = Start-Process (Get-Process -Id $PID).Path -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$tmp\rdp-jiggler.ps1`"", '-DryRun', '-MinInterval', '1', '-MaxInterval', '1'
  try {
    Check 'late jiggler exits while stopped.flag is set' "$($late.WaitForExit(15000))" 'True'
    Check 'late jiggler leaves no pidfile' "$(Test-Path $pidFile)" 'False'
  } finally {
    if (-not $late.HasExited) { $late.Kill(); $late.WaitForExit() }
  }

  # start-build-host.vbs: copy beside stubs that record their arguments.
  Copy-Item (Join-Path $src 'start-build-host.vbs') $tmp
  $stub = 'param($LeaseFile, [switch]$LowPriority, [switch]$AllDays, [switch]$Managed) "managed=$Managed lease=$LeaseFile low=$LowPriority all=$AllDays" | Set-Content "$PSScriptRoot\{0}"'
  Set-Content (Join-Path $tmp 'rdp-jiggler.ps1') ($stub.Replace('{0}', 'jig.txt'))
  Set-Content (Join-Path $tmp 'rdp-jiggler-tray.ps1') ($stub.Replace('{0}', 'tray.txt'))
  $jig = Join-Path $tmp 'jig.txt'; $tray = Join-Path $tmp 'tray.txt'
  $args_ = 'lease=G:\desk-control-ci\lease.json low=True all=True'
  foreach ($flag in $false, $true) {
    Remove-Item $jig, $tray, $flagFile -ErrorAction SilentlyContinue
    if ($flag) { Set-Content $flagFile 'x' }
    & "$env:SystemRoot\System32\cscript.exe" //B //Nologo (Join-Path $tmp 'start-build-host.vbs')
    for ($i = 0; $i -lt 100 -and -not ((Test-Path $tray) -and ($flag -or (Test-Path $jig))); $i++) { Start-Sleep -Milliseconds 200 }
    Start-Sleep -Seconds 2   # let writes finish, and give a wrongly launched jiggler time to show up
    Check "vbs flag=$flag -> tray" ([string](Get-Content $tray -ErrorAction SilentlyContinue)) "managed=True $args_"
    if ($flag) { Check 'vbs flag=True -> no jiggler' "$(Test-Path $jig)" 'False' }
    else { Check 'vbs flag=False -> jiggler' ([string](Get-Content $jig -ErrorAction SilentlyContinue)) "managed=False $args_" }
  }
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "`nFailures: $failures"
exit $failures
