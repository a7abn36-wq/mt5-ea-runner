$ErrorActionPreference = 'Continue'
$Tag    = if ($env:TAG) { $env:TAG } else { 'live1' }
$Symbol = if ($env:SYMBOL) { $env:SYMBOL } else { 'XAUUSD' }
$Period = if ($env:PERIOD) { $env:PERIOD } else { 'M5' }
$Expert = if ($env:EXPERT) { $env:EXPERT } else { 'BWGoldDemo' }
$mt = 'C:\Program Files\MetaTrader 5'

Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep 5
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

$d = (Get-ChildItem "$env:APPDATA\MetaQuotes\Terminal" -Directory | Where-Object { $_.Name.Length -eq 32 } | Select-Object -First 1).FullName
if (-not $d) { throw 'no MetaQuotes terminal data directory' }
"data dir: $d"

# the shipped source is materialized by the workflow step into the workspace
Copy-Item "$PWD\ea.mq5" "$d\MQL5\Experts\$Expert.mq5" -Force
if (Test-Path "$PWD\Dashboard.mqh") { Copy-Item "$PWD\Dashboard.mqh" "$d\MQL5\Experts\" -Force }
if (Test-Path "$PWD\badge.bmp") {
  New-Item -ItemType Directory -Force "$d\MQL5\Images\BlackWolf" | Out-Null
  Copy-Item "$PWD\badge.bmp" "$d\MQL5\Images\BlackWolf\" -Force
}
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Experts\$Expert.mq5`"","/log:`"$PWD\compile_live_$Tag.log`"" -Wait
if (-not (Test-Path "$d\MQL5\Experts\$Expert.ex5")) { "COMPILE-FAILED"; exit 9 }
"COMPILE-OK " + (Get-Item "$d\MQL5\Experts\$Expert.ex5").Length + " bytes"

# open a plain chart with the expert attached, panel on, no tester involved
@"
[StartUp]
Expert=Experts\$Expert
Symbol=$Symbol
Period=$Period
[Charts]
MaxBars=200000
[Experts]
AllowLiveTrading=1
AllowDllImport=0
Enabled=1
Account=0
Profile=0
"@ | Set-Content "$PWD\livechart_$Tag.ini" -Encoding ASCII
"--- livechart_$Tag.ini ---"
Get-Content "$PWD\livechart_$Tag.ini"

Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\livechart_$Tag.ini`""

# give the terminal time to open the chart and the expert time to draw its panel
Start-Sleep 45
Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { "terminal running: " + $_.Id }

for ($i = 1; $i -le 6; $i++) {
  python scripts/live_chart.py $Tag $i 2>&1 | ForEach-Object { "SHOT $_" }
  Start-Sleep 5
}

"live frames: " + ((Get-ChildItem $PWD -Filter "chart_$Tag`_*.png" | Measure-Object).Count)
Get-ChildItem $PWD -Filter "chart_$Tag`_*.png" | ForEach-Object { "FRAME " + $_.Name + " " + $_.Length }
Get-Content "$PWD\chartlog_$Tag.txt" -ErrorAction SilentlyContinue | ForEach-Object { "LOG $_" }
exit 0
