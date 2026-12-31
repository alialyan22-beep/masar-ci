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
$p = Start-Process -FilePath $exe.FullName -PassThru

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
$src = @'
using System;
using System.Runtime.InteropServices;
public class Win32 {
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int cmd);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
}
'@
Add-Type -TypeDefinition $src

# The page pulls its products and pictures from the platform, so give it time.
Start-Sleep -Seconds 40
$p.Refresh()
if ($p.MainWindowHandle -eq 0) { Start-Sleep -Seconds 20; $p.Refresh() }
$h = $p.MainWindowHandle
Write-Host "hwnd: $h"
if ($h -ne 0) {
  [Win32]::ShowWindow($h, 3) | Out-Null
  [Win32]::SetForegroundWindow($h) | Out-Null
  Start-Sleep -Seconds 4
  $r = New-Object Win32+RECT
  [Win32]::GetWindowRect($h, [ref]$r) | Out-Null
  $w = $r.Right - $r.Left
  $hh = $r.Bottom - $r.Top
  Write-Host "window: $w x $hh"
  if ($w -gt 0 -and $hh -gt 0) {
    $bmp = New-Object System.Drawing.Bitmap $w, $hh
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $hdc = $g.GetHdc()
    [Win32]::PrintWindow($h, $hdc, 2) | Out-Null
    $g.ReleaseHdc($hdc)
    $g.Dispose()
    $bmp.Save("$PWD\shot-window.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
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

Get-ChildItem shot-*.png | Select-Object Name, Length | Format-List
