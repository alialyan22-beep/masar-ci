# Runs the Windows build and photographs its window. Called by the windows-shot
# workflow; kept as a file so the YAML stays simple.
$ErrorActionPreference = 'Continue'

# The app itself (BINARY_NAME in windows/CMakeLists.txt), never the CMake
# compiler probe that a recursive search picks up first.
$exe = Get-ChildItem -Recurse -Path build\windows -Filter masar.exe |
       Where-Object { $_.FullName -match 'runner' } |
       Select-Object -First 1
if (-not $exe) { throw 'no exe built' }
Write-Host "exe: $($exe.FullName)"
# The runner's session has no GPU the engine can use, and the window comes out
# transparent; these switches ask the engine for software rendering instead.
$env:FLUTTER_ENGINE_SWITCHES = '1'
$env:FLUTTER_ENGINE_SWITCH_1 = 'enable-software-rendering'
$p = Start-Process -FilePath $exe.FullName -ArgumentList '--enable-software-rendering' -PassThru -RedirectStandardOutput app.out -RedirectStandardError app.err

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$src = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Win32 {
  public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int cmd);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hwnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hwnd, System.Text.StringBuilder text, int max);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  public static List<IntPtr> TopLevel() {
    var list = new List<IntPtr>();
    EnumWindows((h, l) => { if (IsWindowVisible(h) && GetWindowTextLength(h) > 0) list.Add(h); return true; }, IntPtr.Zero);
    return list;
  }
}
'@
Add-Type -TypeDefinition $src

# The page pulls its products and pictures from the platform, and the shot build
# signs in first, so give it time before the camera goes off.
Start-Sleep -Seconds 50
$p.Refresh()
if ($p.MainWindowHandle -eq 0) { Start-Sleep -Seconds 20; $p.Refresh() }
$h = $p.MainWindowHandle
Write-Host "hwnd: $h  exited: $($p.HasExited)  code: $($p.ExitCode)"
if ($h -ne 0) {
  $sb = New-Object System.Text.StringBuilder 512
  [Win32]::GetWindowText($h, $sb, 512) | Out-Null
  Write-Host "title: $($sb.ToString())  iconic: $([Win32]::IsIconic($h))  visible: $([Win32]::IsWindowVisible($h))"
  # A look before anything is moved, so a missing window is visible in the log.
  $b0 = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $s0 = New-Object System.Drawing.Bitmap $b0.Width, $b0.Height
  $g0 = [System.Drawing.Graphics]::FromImage($s0)
  $g0.CopyFromScreen($b0.Location, [System.Drawing.Point]::Empty, $b0.Size)
  $g0.Dispose()
  $s0.Save("$PWD\shot-before.png", [System.Drawing.Imaging.ImageFormat]::Png)
  $s0.Dispose()
  # Every other visible window (the runner's own console among them) is
  # minimised, so nothing can sit on top of the app in the capture.
  foreach ($w in [Win32]::TopLevel()) {
    if ($w -ne $h) { [Win32]::ShowWindow($w, 6) | Out-Null }
  }
  [Win32]::ShowWindow($h, 9) | Out-Null
  # The store wants 1920x1080. The runner's screen is smaller, so the window is
  # made bigger than the screen on purpose and painted with PrintWindow, which
  # asks the app to draw itself instead of copying pixels off the display.
  [Win32]::SetWindowPos($h, [IntPtr](-1), 0, 0, 1920, 1080, 0x0040) | Out-Null
  [Win32]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Seconds 10

  Write-Host "after bring-up  exited: $($p.HasExited)  iconic: $([Win32]::IsIconic($h))  visible: $([Win32]::IsWindowVisible($h))"
  $r = New-Object Win32+RECT
  [Win32]::GetWindowRect($h, [ref]$r) | Out-Null
  $w = $r.Right - $r.Left
  $hh = $r.Bottom - $r.Top
  Write-Host "window: $w x $hh at $($r.Left),$($r.Top)"
  if ($w -gt 0 -and $hh -gt 0) {
    $probe = New-Object System.Drawing.Bitmap $w, $hh
    $pg = [System.Drawing.Graphics]::FromImage($probe)
    $phdc = $pg.GetHdc()
    [Win32]::PrintWindow($h, $phdc, 2) | Out-Null
    $pg.ReleaseHdc($phdc)
    $pg.Dispose()
    $dark = 0
    $total = 0
    for ($y = 0; $y -lt $hh; $y += 20) {
      for ($x = 0; $x -lt $w; $x += 20) {
        $c = $probe.GetPixel($x, $y)
        $total++
        if ($c.R -lt 8 -and $c.G -lt 8 -and $c.B -lt 8) { $dark++ }
      }
    }
    $probe.Dispose()
    Write-Host "painted probe: $dark of $total samples are black"

    $bmp = New-Object System.Drawing.Bitmap $w, $hh
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $g.GetHdc()
    [Win32]::PrintWindow($h, $hdc, 2) | Out-Null
    $g.ReleaseHdc($hdc)
    $g.Dispose()
    $bmp.Save("$PWD\shot-window.png", [System.Drawing.Imaging.ImageFormat]::Png)
    # Exactly 1920x1080, whatever the screen could show.
    $out = New-Object System.Drawing.Bitmap 1920, 1080
    $og = [System.Drawing.Graphics]::FromImage($out)
    $og.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $og.DrawImage($bmp, 0, 0, 1920, 1080)
    $og.Dispose()
    $out.Save("$PWD\shot-1920.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $out.Dispose()
    $bmp.Dispose()

    # What the screen actually shows inside the window rectangle.
    $shot = New-Object System.Drawing.Bitmap $w, $hh
    $g2 = [System.Drawing.Graphics]::FromImage($shot)
    $g2.CopyFromScreen((New-Object System.Drawing.Point $r.Left, $r.Top), [System.Drawing.Point]::Empty, (New-Object System.Drawing.Size $w, $hh))
    $g2.Dispose()
    $shot.Save("$PWD\shot-window-screen.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $shot.Dispose()
  }
}

# A real mouse click on the green «دخول الجلسة» button, found by its colour in
# the picture that was just taken. It is the only green thing in the top of the
# screen (the little round mark is far too small to pass the threshold).
function Find-GreenButton([string] $path, [int] $rows) {
  $img = [System.Drawing.Bitmap]::FromFile($path)
  $w = $img.Width
  $h = [Math]::Min($rows, $img.Height)
  $sx = 0.0; $sy = 0.0; $n = 0
  for ($y = 0; $y -lt $h; $y += 2) {
    for ($x = 0; $x -lt $w; $x += 2) {
      $c = $img.GetPixel($x, $y)
      if ([Math]::Abs($c.R - 22) -lt 20 -and [Math]::Abs($c.G - 163) -lt 20 -and [Math]::Abs($c.B - 74) -lt 20) {
        $sx += $x; $sy += $y; $n++
      }
    }
  }
  $img.Dispose()
  if ($n -lt 80) { return $null }
  return @{ x = [int]($sx / $n); y = [int]($sy / $n); n = $n }
}

if (Test-Path shot-window-screen.png) {
  $hit = Find-GreenButton "$PWD\shot-window-screen.png" 500
  if ($hit) {
    Write-Host "green button at $($hit.x),$($hit.y) ($($hit.n) px)"
    [Win32]::SetCursorPos($hit.x + $r.Left, $hit.y + $r.Top) | Out-Null
    Start-Sleep -Milliseconds 500
    [Win32]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 150
    [Win32]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
    Write-Host 'clicked'
    Start-Sleep -Seconds 12
    $b2 = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $after = New-Object System.Drawing.Bitmap $b2.Width, $b2.Height
    $g3 = [System.Drawing.Graphics]::FromImage($after)
    $g3.CopyFromScreen($b2.Location, [System.Drawing.Point]::Empty, $b2.Size)
    $g3.Dispose()
    $after.Save("$PWD\shot-after-click.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $after.Dispose()
    Write-Host "after click  exited: $($p.HasExited)"
  } else {
    Write-Host 'no green button found in the capture'
  }
}

# The whole screen as a second look, in case the window capture is empty.
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$screen = New-Object System.Drawing.Bitmap $b.Width, $b.Height
$sg = [System.Drawing.Graphics]::FromImage($screen)
$sg.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
$sg.Dispose()
$screen.Save("$PWD\shot-screen.png", [System.Drawing.Imaging.ImageFormat]::Png)
$screen.Dispose()

Write-Host '--- app.out ---'
if (Test-Path app.out) { Get-Content app.out -Tail 40 }
Write-Host '--- app.err ---'
if (Test-Path app.err) { Get-Content app.err -Tail 40 }
Get-ChildItem shot-*.png | Select-Object Name, Length | Format-List
