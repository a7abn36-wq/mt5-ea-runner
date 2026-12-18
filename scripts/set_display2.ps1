# Raise the desktop resolution to the largest mode the adapter offers.
$ErrorActionPreference = 'Continue'
$code = @'
using System;
using System.Runtime.InteropServices;

public class Disp2 {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
    public ushort dmSpecVersion;
    public ushort dmDriverVersion;
    public ushort dmSize;
    public ushort dmDriverExtra;
    public uint dmFields;
    public int dmPositionX;
    public int dmPositionY;
    public uint dmDisplayOrientation;
    public uint dmDisplayFixedOutput;
    public short dmColor;
    public short dmDuplex;
    public short dmYResolution;
    public short dmTTOption;
    public short dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
    public ushort dmLogPixels;
    public uint dmBitsPerPel;
    public uint dmPelsWidth;
    public uint dmPelsHeight;
    public uint dmDisplayFlags;
    public uint dmDisplayFrequency;
    public uint dmICMMethod;
    public uint dmICMIntent;
    public uint dmMediaType;
    public uint dmDitherType;
    public uint dmReserved1;
    public uint dmReserved2;
    public uint dmPanningWidth;
    public uint dmPanningHeight;
  }

  [DllImport("user32.dll", CharSet = CharSet.Unicode)]
  public static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);

  [DllImport("user32.dll", CharSet = CharSet.Unicode)]
  public static extern int ChangeDisplaySettings(ref DEVMODE devMode, int flags);
}
'@
Add-Type -TypeDefinition $code -Language CSharp

$dm = New-Object Disp2+DEVMODE
$dm.dmSize = [System.Runtime.InteropServices.Marshal]::SizeOf([type]'Disp2+DEVMODE')
"devmode size: $($dm.dmSize)"

$best = $null
for ($i = 0; $i -lt 300; $i++) {
  $m = New-Object Disp2+DEVMODE
  $m.dmSize = $dm.dmSize
  if (-not [Disp2]::EnumDisplaySettings($null, $i, [ref]$m)) { break }
  "mode $i : $($m.dmPelsWidth)x$($m.dmPelsHeight) $($m.dmBitsPerPel)bpp $($m.dmDisplayFrequency)Hz"
  if ($m.dmBitsPerPel -ge 32 -and ($null -eq $best -or ($m.dmPelsWidth * $m.dmPelsHeight) -gt ($best.dmPelsWidth * $best.dmPelsHeight))) { $best = $m }
}
if ($best) {
  "setting $($best.dmPelsWidth)x$($best.dmPelsHeight)"
  $r = [Disp2]::ChangeDisplaySettings([ref]$best, 0)
  "ChangeDisplaySettings: $r"
  Start-Sleep 3
} else { "no 32bpp mode enumerated" }
Add-Type -AssemblyName System.Windows.Forms
"screen now: " + [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
