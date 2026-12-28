<#
.SYNOPSIS
  Deploys the jiggler to build-host (G:\rdp-jiggler-ci\) and registers maintainer's HKCU Run entry. Does not start it.

.DESCRIPTION
  Copies the jiggler, tray and build-host launchers from src\ with scp to host 'build-host', then runs a scp'd helper .ps1 over ssh that
  creates the folder (already-copied files verified) and sets HKCU Run 'RdpJigglerBuildHost'. Works from any directory; logs
  under <repo>\.tmp\owner-runs\. Starting the process happens later in maintainer's interactive session. Touches nothing
  else on build-host. Exit codes: 0 done (or dry run), 1 prerequisite missing, 2 step failed.

.PARAMETER DryRun
  Change nothing; print and log what would happen.
#>
[CmdletBinding()]
param([switch]$DryRun)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\owner\owner-run.ps1')
Initialize-OwnerRun 'build-host-deploy'
Write-Log ("build-host jiggler deploy ({0}). Repo: $script:RepoRoot" -f $(if ($DryRun) { 'dry run' } else { 'execute' }))

$remoteDir = 'G:\rdp-jiggler-ci'
$files = @('src\rdp-jiggler.ps1', 'src\rdp-jiggler-tray.ps1', 'src\start-build-host.vbs', 'src\start-build-host.ps1') | ForEach-Object { Join-Path $script:RepoRoot $_ }
foreach ($f in $files) { if (-not (Test-Path -LiteralPath $f)) { Complete-OwnerRun 1 "missing $f" } }
$scp = Find-Tool 'scp'; $ssh = Find-Tool 'ssh'
if (-not $scp -or -not $ssh) { Complete-OwnerRun 1 'scp/ssh not found on PATH.' }

$helper = Join-Path $script:RepoRoot '.tmp\build-host-deploy-remote.ps1'
$helperText = @'
$ErrorActionPreference = 'Stop'
$dir = 'G:\rdp-jiggler-ci'
foreach ($n in 'rdp-jiggler.ps1', 'rdp-jiggler-tray.ps1', 'start-build-host.vbs', 'start-build-host.ps1') { if (-not (Test-Path (Join-Path $dir $n))) { throw "missing $n" } }
$cmd = 'wscript.exe "G:\rdp-jiggler-ci\start-build-host.vbs"'
New-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'RdpJigglerBuildHost' -Value $cmd -PropertyType String -Force | Out-Null
'run value: ' + (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').RdpJigglerBuildHost
'files: ' + ((Get-ChildItem $dir -File | ForEach-Object { '{0} {1}' -f $_.Name, $_.Length }) -join '; ')
'@

if ($DryRun) {
  Write-Log "DRY RUN: ssh build-host mkdir $remoteDir (via cmd)"
  foreach ($f in $files) { Write-Log "DRY RUN: scp $f build-host:G:/rdp-jiggler-ci/" }
  Write-Log "DRY RUN: scp helper -> build-host:G:/rdp-jiggler-ci/build-host-deploy-remote.ps1 ; ssh build-host powershell -File it (sets HKCU Run RdpJigglerBuildHost = wscript.exe `"$remoteDir\start-build-host.vbs`")"
  Write-Log 'DRY RUN: would not start the process.'
  Complete-OwnerRun 0
}

New-Item -ItemType Directory -Force (Split-Path $helper) | Out-Null
Set-Content -LiteralPath $helper -Value $helperText -Encoding UTF8
$code = Invoke-Native $ssh @('build-host', "cmd /c if not exist $remoteDir mkdir $remoteDir")
if ($code -ne 0) { Complete-OwnerRun 2 "mkdir on build-host failed (exit $code)." }
foreach ($f in @($files) + $helper) {
  $code = Invoke-Native $scp @($f, "build-host:$($remoteDir.Replace('\','/'))/")
  if ($code -ne 0) { Complete-OwnerRun 2 "scp $f failed (exit $code)." }
}
$code = Invoke-Native $ssh @('build-host', "powershell -NoProfile -ExecutionPolicy Bypass -File $remoteDir\build-host-deploy-remote.ps1")
if ($code -ne 0) { Complete-OwnerRun 2 "remote step failed (exit $code)." }
Complete-OwnerRun 0
