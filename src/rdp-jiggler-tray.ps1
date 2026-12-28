<#
.SYNOPSIS  System-tray front end for rdp-jiggler.ps1 (ON/OFF, start with Windows). Launch via tray.vbs (hidden).
.NOTES     Left-click toggles. State saved in tray-state.json (default ON, matching the old startup behaviour).
           Exit stops the jiggler but keeps the saved state. Exit codes: 0 normal, 1 error.
           -Managed (build-host, launched by start-build-host.vbs): never starts the jiggler by itself; Off and Exit write
           stopped.flag (the watchdog then stays out), On removes it; no "Start with Windows" item.
           -LeaseFile, -LowPriority and -AllDays are passed on to the jiggler the tray starts.
#>
param(
  [switch]$Managed,
  [string]$LeaseFile = '',
  [switch]$LowPriority,
  [switch]$AllDays
)
$ErrorActionPreference = 'Stop'
# Before the slow Add-Type: the build-host watchdog launches a tray every 5 minutes and the extra copies should leave at once.
$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\RdpJigglerTray', [ref]$created)
if (-not $created) { exit 0 }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Drawing2D; using System.Runtime.InteropServices; using System.Windows.Forms;
public static class Dwm {
  [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int attr, ref int v, int size);
  public static void Round(IntPtr h) { int v = 2; DwmSetWindowAttribute(h, 33, ref v, 4); }
}
public class DarkColors : ProfessionalColorTable {
  static Color Bg = ColorTranslator.FromHtml("#2c2c2c");
  public override Color ToolStripDropDownBackground { get { return Bg; } }
  public override Color ImageMarginGradientBegin { get { return Bg; } }
  public override Color ImageMarginGradientMiddle { get { return Bg; } }
  public override Color ImageMarginGradientEnd { get { return Bg; } }
  public override Color MenuBorder { get { return ColorTranslator.FromHtml("#3f3f3f"); } }
  public override Color ToolStripBorder { get { return ColorTranslator.FromHtml("#3f3f3f"); } }
  public override Color SeparatorDark { get { return ColorTranslator.FromHtml("#3a3a3a"); } }
  public override Color SeparatorLight { get { return Bg; } }
}
public class DarkRenderer : ToolStripProfessionalRenderer {
  public DarkRenderer() : base(new DarkColors()) { RoundedEdges = false; }
  protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e) { e.Graphics.Clear(ColorTranslator.FromHtml("#2c2c2c")); }
  protected override void OnRenderImageMargin(ToolStripRenderEventArgs e) { }
  protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e) {
    using (var p = new Pen(ColorTranslator.FromHtml("#3f3f3f"))) e.Graphics.DrawRectangle(p, 0, 0, e.ToolStrip.Width - 1, e.ToolStrip.Height - 1);
  }
  protected override void OnRenderMenuItemBackground(ToolStripItemRenderEventArgs e) {
    if (!e.Item.Selected || !e.Item.Enabled || "head".Equals(e.Item.Tag)) return;
    e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
    var r = new Rectangle(4, 1, e.Item.Width - 9, e.Item.Height - 3);
    using (var p = new GraphicsPath()) { int d = 8; p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90); p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure();
      using (var b = new SolidBrush(ColorTranslator.FromHtml("#3a3a3a"))) e.Graphics.FillPath(b, p); }
  }
  protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) { e.TextColor = "head".Equals(e.Item.Tag) ? e.Item.ForeColor : Color.FromArgb(240, 240, 240); base.OnRenderItemText(e); }
  protected override void OnRenderItemCheck(ToolStripItemImageRenderEventArgs e) {
    e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
    var r = e.ImageRectangle;
    using (var pen = new Pen(Color.FromArgb(240, 240, 240), 1.8f)) e.Graphics.DrawLines(pen, new[] { new PointF(r.X + 3, r.Y + r.Height / 2f), new PointF(r.X + r.Width / 2.5f, r.Bottom - 4), new PointF(r.Right - 3, r.Y + 4) });
  }
  protected override void OnRenderSeparator(ToolStripSeparatorRenderEventArgs e) {
    using (var p = new Pen(ColorTranslator.FromHtml("#3a3a3a"))) e.Graphics.DrawLine(p, 4, e.Item.Height / 2, e.Item.Width - 5, e.Item.Height / 2);
  }
}
"@
$root = $PSScriptRoot
$pidFile = Join-Path $root 'rdp-jiggler.pid'
$stateFile = Join-Path $root 'tray-state.json'
$flagFile = Join-Path $root 'stopped.flag'
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'RDP Jiggler.lnk'
$launcher = Join-Path $root 'tray.vbs'

function Get-JigProc {
  if (-not (Test-Path $pidFile)) { return $null }
  $p = Get-Process -Id ([int](Get-Content $pidFile -ErrorAction SilentlyContinue)) -ErrorAction SilentlyContinue
  if ($p -and $p.ProcessName -like 'powershell*') { return $p }
  $null
}
function Start-Jig {
  if ($Managed) { Remove-Item $flagFile -ErrorAction SilentlyContinue }
  if (Get-JigProc) { return }
  $a = '-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-File',"`"$root\rdp-jiggler.ps1`""
  if ($LeaseFile) { $a += '-LeaseFile', "`"$LeaseFile`"" }
  if ($LowPriority) { $a += '-LowPriority' }
  if ($AllDays) { $a += '-AllDays' }
  Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $a
}
function Stop-Jig {
  if ($Managed) { Set-Content $flagFile (Get-Date -Format o) }   # first, so the watchdog cannot relaunch
  $p = Get-JigProc
  if ($p) { Stop-Process -Id $p.Id -ErrorAction SilentlyContinue }
  Remove-Item $pidFile -ErrorAction SilentlyContinue
}
function Save-State($on) { @{ on = [bool]$on } | ConvertTo-Json | Set-Content $stateFile }
function New-Icon($on) {
  $sz = [System.Windows.Forms.SystemInformation]::SmallIconSize.Width * 2   # draw 2x, downscale for crisp edges
  $big = New-Object System.Drawing.Bitmap $sz, $sz
  $g = [System.Drawing.Graphics]::FromImage($big); $g.SmoothingMode = 'AntiAlias'
  $col = if ($on) { [System.Drawing.Color]::FromArgb(46, 224, 160) } else { [System.Drawing.Color]::FromArgb(140, 140, 140) }
  $u = $sz / 32.0; $pen = New-Object System.Drawing.Pen $col, (2.6 * $u)
  $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
  # mouse body, button line, wheel
  $g.DrawArc($pen, 9*$u, 6*$u, 14*$u, 14*$u, 180, 180)
  $g.DrawLine($pen, 9*$u, 13*$u, 9*$u, 21*$u); $g.DrawLine($pen, 23*$u, 13*$u, 23*$u, 21*$u)
  $g.DrawArc($pen, 9*$u, 14*$u, 14*$u, 14*$u, 0, 180)
  $g.DrawLine($pen, 16*$u, 8*$u, 16*$u, 13*$u)
  if ($on) { $p2 = New-Object System.Drawing.Pen $col, (2 * $u); $p2.StartCap='Round'; $p2.EndCap='Round'
    $g.DrawArc($p2, 2*$u, 10*$u, 7*$u, 12*$u, 120, 120); $g.DrawArc($p2, 23*$u, 10*$u, 7*$u, 12*$u, -60, 120) }
  else { $sl = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(230,230,230)), (2.6 * $u); $sl.StartCap='Round'; $sl.EndCap='Round'
    $g.DrawLine($sl, 5*$u, 27*$u, 27*$u, 4*$u) }
  $g.Dispose()
  $s = $sz / 2; $bmp = New-Object System.Drawing.Bitmap $s, $s
  $g2 = [System.Drawing.Graphics]::FromImage($bmp); $g2.InterpolationMode = 'HighQualityBicubic'; $g2.DrawImage($big, 0, 0, $s, $s); $g2.Dispose()
  [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
}
function New-Dot($col) {
  $b = New-Object System.Drawing.Bitmap 16, 16; $g = [System.Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'
  $br = New-Object System.Drawing.SolidBrush $col; $g.FillEllipse($br, 4, 4, 8, 8); $g.Dispose(); $b
}$iconOn = New-Icon $true; $iconOff = New-Icon $false

$ni = New-Object System.Windows.Forms.NotifyIcon
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.Renderer = New-Object DarkRenderer
$menu.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
$menu.ShowImageMargin = $true; $menu.Padding = New-Object System.Windows.Forms.Padding(0, 4, 0, 4)
$dotOn = New-Dot ([System.Drawing.Color]::FromArgb(46, 224, 160)); $dotOff = New-Dot ([System.Drawing.Color]::FromArgb(140, 140, 140))
$miHead = New-Object System.Windows.Forms.ToolStripMenuItem; $miHead.Tag = 'head'
$miHead.Padding = New-Object System.Windows.Forms.Padding(2, 7, 2, 7)
[void]$menu.Items.Add($miHead)
[void]$menu.Items.Add('-')
$miToggle = $menu.Items.Add('Turn off')
[void]$menu.Items.Add('-')
$miStart = $menu.Items.Add('Start with Windows')
$sepStart = $menu.Items.Add('-')
if ($Managed) { $miStart.Visible = $false; $sepStart.Visible = $false }   # HKCU Run owns startup there
$miExit = $menu.Items.Add('Exit')
foreach ($i in @($miToggle, $miStart, $miExit)) { $i.Padding = New-Object System.Windows.Forms.Padding(2, 7, 2, 7) }$ni.ContextMenuStrip = $menu; $menu.add_Opening({ Refresh-Ui }); $menu.add_Opened({ [Dwm]::Round($menu.Handle) })

function Refresh-Ui {
  $p = Get-JigProc; $on = [bool]$p
  $ni.Icon = if ($on) { $iconOn } else { $iconOff }
  $ni.Text = if ($on) { 'RDP Jiggler: ON' } else { 'RDP Jiggler: OFF' }
  $miHead.Image = if ($on) { $dotOn } else { $dotOff }
  $miHead.ForeColor = if ($on) { [System.Drawing.Color]::FromArgb(235, 235, 235) } else { [System.Drawing.Color]::FromArgb(170, 170, 170) }
  $up = ''
  if ($on) { try { $ts = (Get-Date) - $p.StartTime; $up = if ($ts.TotalHours -ge 1) { '  -  {0}h {1:00}m' -f [int][math]::Floor($ts.TotalHours), $ts.Minutes } else { '  -  {0}m' -f [int]$ts.TotalMinutes } } catch {} }
  $miHead.Text = $ni.Text + $up
  $miToggle.Text = if ($on) { 'Turn off' } else { 'Turn on' }
  $miStart.Checked = Test-Path $lnk
}function Set-On($on) { if ($on) { Start-Jig; Start-Sleep -Milliseconds 1500 } else { Stop-Jig }; Save-State $on; Refresh-Ui }

$miToggle.add_Click({ Set-On (-not (Get-JigProc)) })
$miStart.add_Click({
  if (Test-Path $lnk) { Remove-Item $lnk } else {
    $s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
    $s.TargetPath = "$env:WINDIR\System32\wscript.exe"; $s.Arguments = "`"$launcher`""; $s.WorkingDirectory = $root; $s.Save()
  }
  Refresh-Ui })
$ni.add_MouseClick({ if ($_.Button -eq 'Left') { Set-On (-not (Get-JigProc)) } })
$miExit.add_Click({ Stop-Jig; $ni.Visible = $false; [System.Windows.Forms.Application]::Exit() })

$timer = New-Object System.Windows.Forms.Timer; $timer.Interval = 3000
$timer.add_Tick({ Refresh-Ui }); $timer.Start()

function Restore-State {
  if ($Managed) { return }   # start-build-host.vbs decides whether the jiggler runs
  $want = $true
  if (Test-Path $stateFile) { try { $want = [bool](Get-Content $stateFile -Raw | ConvertFrom-Json).on } catch {} }
  if ($want) { Start-Jig; Start-Sleep -Milliseconds 1500 }
}
Restore-State
$ni.Visible = $true; Refresh-Ui
[System.Windows.Forms.Application]::Run()
$mutex.ReleaseMutex()


