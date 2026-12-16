# Compiles the Wolf SuperTrend Fusion indicator from ind.mq5, puts it on a
# XAUUSD chart and screenshots the chart. The source is deleted at the end.
$ErrorActionPreference = 'Continue'
$Tag    = $env:TAG
$Symbol = $env:SYMBOL
$Period = $env:PERIOD
$mt = 'C:\Program Files\MetaTrader 5'

Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 5
$d = (Get-ChildItem "$env:APPDATA\MetaQuotes\Terminal" -Directory | Where-Object { $_.Name.Length -eq 32 } | Select-Object -First 1).FullName
if (-not $d) { throw 'no MetaQuotes terminal data directory' }
"data dir: $d"

# ---------- compile the indicator ----------
New-Item -ItemType Directory -Force "$d\MQL5\Indicators" | Out-Null
New-Item -ItemType Directory -Force "$d\MQL5\Scripts"    | Out-Null
New-Item -ItemType Directory -Force "$d\MQL5\Files"      | Out-Null
Copy-Item "$PWD\ind.mq5" "$d\MQL5\Indicators\WolfSuperTrendFusion.mq5" -Force
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Indicators\WolfSuperTrendFusion.mq5`"","/log:`"$PWD\compile_ind_$Tag.log`"" -Wait
$clog = Get-Content "compile_ind_$Tag.log" -Encoding Unicode -ErrorAction SilentlyContinue
$clog | ForEach-Object { "CI $_" }
if (-not (Test-Path "$d\MQL5\Indicators\WolfSuperTrendFusion.ex5")) { "COMPILE-FAILED - no ex5 produced"; exit 3 }
"COMPILE-OK WolfSuperTrendFusion.ex5 $((Get-Item "$d\MQL5\Indicators\WolfSuperTrendFusion.ex5").Length) bytes"

# ---------- compile the chart script ----------
Copy-Item "$PWD\scripts\chart_setup.mq5" "$d\MQL5\Scripts\" -Force
Start-Process "$mt\MetaEditor64.exe" -ArgumentList "/compile:`"$d\MQL5\Scripts\chart_setup.mq5`"","/log:`"$PWD\compile_chart_$Tag.log`"" -Wait
Get-Content "compile_chart_$Tag.log" -Encoding Unicode -ErrorAction SilentlyContinue | ForEach-Object { "CC $_" }
if (-not (Test-Path "$d\MQL5\Scripts\chart_setup.ex5")) { "CHARTSCRIPT-FAILED"; exit 4 }

      $tpl = @"
<chart>
id=130000000000000000
symbol=$Symbol
period=15
leftpos=0
digits=2
charttype=1
scale=0
graph=1
fore=0
grid=0
volume=0
ohlc=0
one_click=0
scroll=1
shift=0
shift_size=20
fixed_pos=0
window_left=88
window_top=88
window_right=732
window_bottom=484
window_type=1
floating=0
tester=0
trade_show=1
profile=0
<window>
height=100
objects=0
<indicator>
name=WolfSuperTrendFusion
path=Indicators\WolfSuperTrendFusion.ex5
apply=0
show_data=1
scale_inherit=0
scale_line=0
scale_line_percent=50
scale_line_value=0.000000
</indicator>
</window>
</chart>
"@
      New-Item -ItemType Directory -Force "$d\MQL5\Profiles\Templates" | Out-Null
      [System.IO.File]::WriteAllText("$d\MQL5\Profiles\Templates\wolf.tpl", $tpl, (New-Object System.Text.UTF8Encoding($false)))
      "template written: $((Get-Item "$d\MQL5\Profiles\Templates\wolf.tpl").Length) bytes"
"symbol=$Symbol`r`nperiod=$Period`r`npalette=$env:PALETTE`r`n" | Set-Content "$d\MQL5\Files\chart.cfg" -Encoding ASCII
Remove-Item "$d\MQL5\Files\chart_status.txt" -ErrorAction SilentlyContinue

"[Charts]`r`nMaxBars=20000000`r`n[StartUp]`r`nScript=chart_setup`r`n" | Set-Content "$PWD\chart.ini" -Encoding ASCII
Start-Process "$mt\terminal64.exe" -ArgumentList "/config:`"$PWD\chart.ini`""

$t = 0
while ($t -lt 420) {
  $probe = Get-Content "$d\MQL5\Files\chart_status.txt" -Raw -ErrorAction SilentlyContinue
  if ($probe -and ($probe -match 'ready wide' -or $probe -match 'failed')) { break }
  Start-Sleep 5; $t += 5
}
"chart status wait ${t}s"
Get-Content "$d\MQL5\Files\chart_status.txt" -ErrorAction SilentlyContinue | ForEach-Object { "STATUS $_" }
Copy-Item "$d\MQL5\Files\chart_status.txt" . -Force -ErrorAction SilentlyContinue
Copy-Item "$d\MQL5\Files\wstf_signals_*.txt" . -Force -ErrorAction SilentlyContinue
Copy-Item "$d\MQL5\Files\wstf_draw.txt" . -Force -ErrorAction SilentlyContinue

Start-Sleep 8
for ($i = 1; $i -le 4; $i++) {
  if ($i -eq 1) { python scripts/chart_shot.py $Tag $i panels 2>&1 | ForEach-Object { "SHOT $_" } }
  else          { python scripts/chart_shot.py $Tag $i 2>&1 | ForEach-Object { "SHOT $_" } }
  if ($i -eq 2) {
    # the script switches to the tight view after 45 s; wait for it
    $t3 = 0
    while ($t3 -lt 180) {
      $probe = Get-Content "$d\MQL5\Files\chart_status.txt" -Raw -ErrorAction SilentlyContinue
      if ($probe -and $probe -match 'ready zoom') { break }
      Start-Sleep 5; $t3 += 5
    }
    "zoom wait ${t3}s"
    Start-Sleep 12
  } else { Start-Sleep 8 }
  Copy-Item "$d\MQL5\Files\wstf_signals_*.txt" . -Force -ErrorAction SilentlyContinue
  Copy-Item "$d\MQL5\Files\wstf_draw.txt" . -Force -ErrorAction SilentlyContinue
}

Get-Content "wstf_signals_$($Symbol)_$($Period).txt" -ErrorAction SilentlyContinue | Select-Object -First 40 | ForEach-Object { "SIG $_" }

Get-Process terminal64 -ErrorAction SilentlyContinue | ForEach-Object { $_.CloseMainWindow() | Out-Null }
Start-Sleep 5
Get-Process terminal64 -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-Item "$d\MQL5\Indicators\WolfSuperTrendFusion.mq5" -Force -ErrorAction SilentlyContinue
Remove-Item "$d\MQL5\Scripts\chart_setup.mq5" -Force -ErrorAction SilentlyContinue
"done"
