# Raise the runner's desktop resolution to the largest mode the display driver
# offers, so a tester screenshot is not a 1024x768 strip.
$ErrorActionPreference = 'Continue'
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class Disp {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
  public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
    public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
    public int dmFields;
    public int dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
    public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
    public short dmLogPixels;
    public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
    public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
  }
  [DllImport("user32.dll")] public static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
  [DllImport("user32.dll")] public static extern int ChangeDisplaySettings(ref DEVMODE dm, int flags);
}
"@
$best = $null
for ($i = 0; $i -lt 200; $i++) {
  $dm = New-Object Disp+DEVMODE
  $dm.dmSize = [System.Runtime.InteropServices.Marshal]::SizeOf($dm)
  if (-not [Disp]::EnumDisplaySettings($null, $i, [ref]$dm)) { break }
  "mode $i : $($dm.dmPelsWidth)x$($dm.dmPelsHeight) $($dm.dmBitsPerPel)bpp $($dm.dmDisplayFrequency)Hz"
  if ($dm.dmBitsPerPel -ge 32 -and ($null -eq $best -or ($dm.dmPelsWidth * $dm.dmPelsHeight) -gt ($best.dmPelsWidth * $best.dmPelsHeight))) { $best = $dm }
}
if ($best) {
  "setting $($best.dmPelsWidth)x$($best.dmPelsHeight)"
  $r = [Disp]::ChangeDisplaySettings([ref]$best, 0)
  "ChangeDisplaySettings returned $r"
} else { "no 32bpp mode found" }
Add-Type -AssemblyName System.Windows.Forms
"screen now: " + [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
