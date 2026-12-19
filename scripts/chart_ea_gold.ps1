# Compiles the Wolf EA from ea.mq5 and screenshots a chart the EA draws on.
# The source is deleted at the end.
$ErrorActionPreference = 'Continue'
$Tag    = $env:TAG
$Symbol = $env:SYMBOL
$Period = $env:PERIOD
$Expert = if ($env:EXPERT) { $env:EXPERT } else { 'WolfSTFusionPro' }
$mt = 'C:\Program Files\MetaTrader 5'

$perNum = switch ($Period) { 'M5' { 5 } 'M15' { 15 } 'M30' { 30 } 'H1' { 60 } 'H4' { 240 } default { 15 } }

Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 5
$d = (Get-ChildItem "$env:APPDATA\MetaQuotes\Terminal" -Directory | Where-Object { $_.Name.Length -eq 32 } | Select-Object -First 1).FullName
if (-not $d) { throw 'no MetaQuotes terminal data directory' }
"data dir: $d"

New-Item -ItemType Directory -Force "$d\MQL5\Experts" | Out-Null
New-Item -ItemType Directory -Force "$d\MQL5\Scripts" | Out-Null
New-Item -ItemType Directory -Force "$d\MQL5\Files"   | Out-Null

# ---------- compile the expert ----------
Copy-Item "$PWD\ea.mq5" "$d\MQL5\Experts\$Expert.mq5" -Force
Copy-Item "$PWD\Dashboard.mqh" "$d\MQL5\Experts\Dashboard.mqh" -Force
New-Item -ItemType Directory -Force "$d\MQL5\Images\BlackWolf" | Out-Null
Copy-Item "$PWD\badge.bmp" "$d\MQL5\Images\BlackWolf\badge.bmp" -Force
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Experts\$Expert.mq5`"","/log:`"$PWD\compile_ea_$Tag.log`"" -Wait
Get-Content "compile_ea_$Tag.log" -Encoding Unicode -ErrorAction SilentlyContinue | ForEach-Object { "CE $_" }
if (-not (Test-Path "$d\MQL5\Experts\$Expert.ex5")) { "COMPILE-FAILED - no ex5 produced"; exit 3 }
"COMPILE-OK $Expert.ex5 $((Get-Item "$d\MQL5\Experts\$Expert.ex5").Length) bytes"

# ---------- compile the chart script ----------
Copy-Item "$PWD\scripts\chart_setup_ea.mq5" "$d\MQL5\Scripts\" -Force
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Scripts\chart_setup_ea.mq5`"","/log:`"$PWD\compile_chart_ea_$Tag.log`"" -Wait
Get-Content "compile_chart_ea_$Tag.log" -Encoding Unicode -ErrorAction SilentlyContinue | ForEach-Object { "CC $_" }
if (-not (Test-Path "$d\MQL5\Scripts\chart_setup_ea.ex5")) { "CHARTSCRIPT-FAILED"; exit 4 }

# the terminal shows the One Click Trading disclaimer on first start unless the
# default template has the panel off
$dtpl = @"
<chart>
id=130000000000000000
symbol=$Symbol
period=$perNum
charttype=1
one_click=0
scroll=1
scale=0
<window>
height=100
objects=0
</window>
</chart>
"@
New-Item -ItemType Directory -Force "$d\MQL5\Profiles\Templates" | Out-Null
[System.IO.File]::WriteAllText("$d\MQL5\Profiles\Templates\Default.tpl", $dtpl, (New-Object System.Text.UTF8Encoding($false)))

"symbol=$Symbol`r`nperiod=$Period`r`npalette=$env:PALETTE`r`n" | Set-Content "$d\MQL5\Files\chart.cfg" -Encoding ASCII
"$Expert" | Set-Content "$d\MQL5\Files\ea_name.txt" -Encoding ASCII
Remove-Item "$d\MQL5\Files\chart_status.txt" -ErrorAction SilentlyContinue

"[Common]`r`nAllowLiveTrading=1`r`nAllowDllImport=1`r`n[StartUp]`r`nExpert=$Expert`r`nSymbol=$Symbol`r`nPeriod=$Period`r`nScript=chart_setup_ea`r`n[Charts]`r`nMaxBars=20000000`r`n" | Set-Content "$PWD\chart_ea.ini" -Encoding ASCII
Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\chart_ea.ini`""
Start-Sleep 12
python scripts/dismiss_modal.py 2>&1 | ForEach-Object { "DISMISS $_" }
Start-Sleep 3

$t = 0
while ($t -lt 420) {
  $probe = Get-Content "$d\MQL5\Files\chart_status.txt" -Raw -ErrorAction SilentlyContinue
  if ($probe -and ($probe -match 'ready wide' -or $probe -match 'no chart available')) { break }
  Start-Sleep 5; $t += 5
}
"chart status wait ${t}s"
Get-Content "$d\MQL5\Files\chart_status.txt" -ErrorAction SilentlyContinue | ForEach-Object { "STATUS $_" }
Copy-Item "$d\MQL5\Files\chart_status.txt" . -Force -ErrorAction SilentlyContinue

Start-Sleep 10
for ($i = 1; $i -le 4; $i++) {
  python scripts/dismiss_modal.py 2>&1 | ForEach-Object { "DISMISS $_" }
  if ($i -eq 1) { python scripts/chart_shot.py $Tag $i panels 2>&1 | ForEach-Object { "SHOT $_" } }
  else          { python scripts/chart_shot.py $Tag $i 2>&1 | ForEach-Object { "SHOT $_" } }
  if ($i -eq 2) {
    $t3 = 0
    while ($t3 -lt 180) {
      $probe = Get-Content "$d\MQL5\Files\chart_status.txt" -Raw -ErrorAction SilentlyContinue
      if ($probe -and $probe -match 'ready zoom') { break }
      Start-Sleep 5; $t3 += 5
    }
    "zoom wait ${t3}s"
    Start-Sleep 12
  } else { Start-Sleep 8 }
}

Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep 5
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-Item "$d\MQL5\Experts\$Expert.mq5" -Force -ErrorAction SilentlyContinue
Remove-Item "$d\MQL5\Scripts\chart_setup_ea.mq5" -Force -ErrorAction SilentlyContinue
"done"
